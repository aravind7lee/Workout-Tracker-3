import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import '../services/local_db.dart';
import '../services/socket_service.dart';

class AppState extends ChangeNotifier {
  final LocalDb _db = LocalDb.instance;
  final ApiService _api = ApiService.instance;
  final SocketService _socket = SocketService.instance;

  ThemeMode _themeMode = ThemeMode.dark;
  UserProfile? _currentUser;
  String? _token;
  bool _initialized = false;
  bool _isOnline = true;
  bool _socketConnected = false;
  bool _isSyncing = false;
  int _onlineAthletes = 1;
  int _pendingSyncCount = 0;
  String _activeChatRoom = 'general';

  List<ExerciseItem> _exercises = [];
  List<FoodCatalogItem> _foodCatalog = [];
  List<Map<String, dynamic>> _splitsCatalog = [];

  List<WorkoutSessionRecord> _workouts = [];
  List<WorkoutPlanRecord> _plans = [];
  List<MealLogRecord> _meals = [];
  NutritionTargets _nutritionTargets = const NutritionTargets();
  List<BodyMetricRecord> _bodyMetrics = [];
  Map<String, PersonalRecord> _personalRecords = {};
  Set<String> _favorites = {};

  final Map<String, List<ChatMessageRecord>> _chatByRoom = {
    'general': [],
    'prs': [],
    'nutrition': [],
    'form-check': [],
  };
  final Map<String, Set<String>> _typingUsersByRoom = {};
  List<CommunityPostRecord> _communityPosts = [];

  StreamSubscription<List<ConnectivityResult>>? _connSub;

  ThemeMode get themeMode => _themeMode;
  bool get isDark => _themeMode == ThemeMode.dark;
  UserProfile? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  bool get isCloudUser => _currentUser != null && !_currentUser!.isOfflineGuest && (_token?.isNotEmpty ?? false);
  bool get initialized => _initialized;
  bool get isOnline => _isOnline;
  bool get socketConnected => _socketConnected;
  bool get isSyncing => _isSyncing;
  int get onlineAthletes => _onlineAthletes;
  int get pendingSyncCount => _pendingSyncCount;
  String get activeChatRoom => _activeChatRoom;

  List<ExerciseItem> get exercises => _exercises;
  List<FoodCatalogItem> get foodCatalog => _foodCatalog;
  List<Map<String, dynamic>> get splitsCatalog => _splitsCatalog;
  List<WorkoutSessionRecord> get workouts => _workouts;
  List<WorkoutPlanRecord> get plans => _plans;
  List<MealLogRecord> get meals => _meals;
  NutritionTargets get nutritionTargets => _nutritionTargets;
  List<BodyMetricRecord> get bodyMetrics => _bodyMetrics;
  Map<String, PersonalRecord> get personalRecords => _personalRecords;
  Set<String> get favorites => _favorites;
  List<CommunityPostRecord> get communityPosts => _communityPosts;

  List<ChatMessageRecord> messagesForRoom(String room) => _chatByRoom[room] ?? const [];
  List<String> typingForRoom(String room) => (_typingUsersByRoom[room] ?? const {}).toList();

  Future<void> bootstrap() async {
    if (_initialized) return;

    final prefs = await SharedPreferences.getInstance();
    final savedTheme = prefs.getString('theme') ?? 'dark';
    _themeMode = savedTheme == 'light' ? ThemeMode.light : ThemeMode.dark;

    _token = prefs.getString('auth_token');
    final savedUserJson = prefs.getString('auth_user');
    if (savedUserJson != null && savedUserJson.isNotEmpty) {
      try {
        _currentUser = UserProfile.fromJson(jsonDecode(savedUserJson) as Map<String, dynamic>);
      } catch (_) {}
    }

    _api.setToken(_token);
    _api.onTokenRefreshed = (newToken) async {
      _token = newToken;
      final p = await SharedPreferences.getInstance();
      await p.setString('auth_token', newToken);
    };

    await _loadBundledAssets();
    await _loadFromLocalDb();
    await _seedStarterPlansIfEmpty();

    _wireSocketListeners();
    await _initConnectivity();

    _initialized = true;
    notifyListeners();

    if (isCloudUser && _isOnline) {
      unawaited(refreshAndSyncAll());
    }
  }

  Future<void> _loadBundledAssets() async {
    try {
      final exRaw = await rootBundle.loadString('assets/data/exercises.json');
      final exList = jsonDecode(exRaw) as List;
      _exercises = exList.map((e) => ExerciseItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {}

    try {
      final foodRaw = await rootBundle.loadString('assets/data/foods.json');
      final fList = jsonDecode(foodRaw) as List;
      _foodCatalog = fList.map((e) => FoodCatalogItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {}

    try {
      final splitRaw = await rootBundle.loadString('assets/data/splits.json');
      final sList = jsonDecode(splitRaw) as List;
      _splitsCatalog = sList.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {}
  }

  Future<void> _loadFromLocalDb() async {
    _workouts = await _db.getWorkouts();
    _plans = await _db.getPlans();
    _meals = await _db.getMeals();
    _bodyMetrics = await _db.getBodyMetrics();
    _personalRecords = await _db.getPersonalRecords();
    _favorites = await _db.getFavorites();
    _communityPosts = await _db.getCommunityPosts();
    _pendingSyncCount = await _db.getSyncQueueCount();

    for (final r in ['general', 'prs', 'nutrition', 'form-check']) {
      _chatByRoom[r] = await _db.getChatMessages(r);
    }

    final targetsRaw = await _db.getKV('nutrition_targets');
    if (targetsRaw != null) {
      try {
        _nutritionTargets = NutritionTargets.fromJson(jsonDecode(targetsRaw) as Map<String, dynamic>);
      } catch (_) {}
    }
  }

  Future<void> _seedStarterPlansIfEmpty() async {
    if (_plans.isNotEmpty) return;
    final starter = WorkoutPlanRecord(
      localId: 'starter-ppl-push',
      name: 'Push Day (Starter)',
      description: 'Offline-ready chest, shoulders & triceps strength split',
      category: 'Strength',
      updatedAt: DateTime.now(),
      synced: true,
      exercises: const [
        PlanExerciseItem(name: 'Barbell Bench Press', sets: 4, reps: '6-8', weight: 60, muscle: 'Chest'),
        PlanExerciseItem(name: 'Overhead Press', sets: 3, reps: '8-10', weight: 40, muscle: 'Shoulders'),
        PlanExerciseItem(name: 'Incline Dumbbell Press', sets: 3, reps: '8-10', weight: 22.5, muscle: 'Chest'),
        PlanExerciseItem(name: 'Lateral Raises', sets: 3, reps: '12-15', weight: 10, muscle: 'Shoulders'),
      ],
    );
    await _db.upsertPlan(starter);
    _plans = [starter];
  }

  Future<void> _initConnectivity() async {
    try {
      final results = await Connectivity().checkConnectivity();
      _isOnline = results.any((r) => r != ConnectivityResult.none);
      if (_isOnline && isCloudUser) {
        _socket.connect(_token!);
      }
      _connSub = Connectivity().onConnectivityChanged.listen((results) {
        final nowOnline = results.any((r) => r != ConnectivityResult.none);
        final becameOnline = !_isOnline && nowOnline;
        _isOnline = nowOnline;
        if (nowOnline && isCloudUser) {
          _socket.connect(_token!);
          if (becameOnline) {
            unawaited(refreshAndSyncAll());
          }
        } else if (!nowOnline) {
          _socket.disconnect();
        }
        notifyListeners();
      });
    } catch (_) {
      _isOnline = true;
    }
  }

  void _wireSocketListeners() {
    _socket.onConnectionChanged = (connected) {
      _socketConnected = connected;
      if (connected) {
        _socket.joinRoom(_activeChatRoom);
      }
      notifyListeners();
    };

    _socket.onOnlineCount = (count) {
      _onlineAthletes = count;
      notifyListeners();
    };

    _socket.onChatMessage = (raw) async {
      final msg = ChatMessageRecord.fromJson(raw);
      await _db.upsertChatMessage(msg);
      final list = List<ChatMessageRecord>.from(_chatByRoom[msg.room] ?? const []);
      final idx = list.indexWhere((m) => m.localId == msg.localId || (msg.remoteId != null && m.remoteId == msg.remoteId));
      if (idx >= 0) {
        list[idx] = msg;
      } else {
        list.add(msg);
      }
      _chatByRoom[msg.room] = list;
      notifyListeners();
    };

    _socket.onChatDeleted = (raw) async {
      final room = (raw['room'] ?? 'general').toString();
      final msgId = (raw['messageId'] ?? '').toString();
      final list = List<ChatMessageRecord>.from(_chatByRoom[room] ?? const []);
      list.removeWhere((m) => m.remoteId == msgId || m.localId == msgId);
      _chatByRoom[room] = list;
      notifyListeners();
    };

    _socket.onTyping = (raw) {
      final room = (raw['room'] ?? 'general').toString();
      final name = (raw['userName'] ?? 'Athlete').toString();
      final isTyping = raw['isTyping'] == true;
      final set = Set<String>.from(_typingUsersByRoom[room] ?? const {});
      if (isTyping) {
        set.add(name);
      } else {
        set.remove(name);
      }
      _typingUsersByRoom[room] = set;
      notifyListeners();
    };

    _socket.onCommunityPostCreated = (_) => unawaited(loadCommunityPosts());
    _socket.onCommunityPostLiked = (_) => unawaited(loadCommunityPosts());
    _socket.onCommunityPostCommented = (_) => unawaited(loadCommunityPosts());
    _socket.onCommunityPostDeleted = (_) => unawaited(loadCommunityPosts());
    _socket.onDataSyncSignal = (_) => unawaited(refreshAndSyncAll());
  }

  // ---- THEME ----
  Future<void> toggleTheme() async {
    _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme', _themeMode == ThemeMode.dark ? 'dark' : 'light');
  }

  // ---- AUTH ----
  Future<void> continueOffline({String name = 'Gym Athlete'}) async {
    _currentUser = UserProfile.offlineGuest(name: name.trim().isEmpty ? 'Gym Athlete' : name.trim());
    _token = null;
    _api.setToken(null);
    _socket.disconnect();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_user', jsonEncode(_currentUser!.toJson()));
    await prefs.remove('auth_token');
    notifyListeners();
  }

  Future<void> loginCloud(String email, String password) async {
    final res = await _api.login(email.trim(), password);
    await _saveCloudSession(res);
  }

  Future<void> registerCloud(String name, String email, String password) async {
    final res = await _api.register(name.trim(), email.trim(), password);
    await _saveCloudSession(res);
  }

  Future<void> _saveCloudSession(Map<String, dynamic> res) async {
    final token = (res['token'] ?? '').toString();
    final userMap = Map<String, dynamic>.from((res['user'] as Map?) ?? {});
    _token = token;
    _currentUser = UserProfile.fromJson(userMap);
    _api.setToken(token);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
    await prefs.setString('auth_user', jsonEncode(_currentUser!.toJson()));
    _socket.connect(token);
    notifyListeners();
    unawaited(refreshAndSyncAll());
  }

  Future<void> logout() async {
    _socket.disconnect();
    _token = null;
    _currentUser = null;
    _api.setToken(null);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('auth_user');
    notifyListeners();
  }

  // ---- DASHBOARD STATS COMPUTED LOCALLY (100% OFFLINE CAPABLE) ----
  int get totalWorkouts => _workouts.length;

  int get todayWorkouts {
    final now = DateTime.now();
    return _workouts
        .where((w) =>
            w.completedAt.year == now.year &&
            w.completedAt.month == now.month &&
            w.completedAt.day == now.day)
        .length;
  }

  int get weeklyWorkouts {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    return _workouts.where((w) => w.completedAt.isAfter(cutoff)).length;
  }

  int get currentStreakDays {
    if (_workouts.isEmpty) return 0;
    final dayKeys = _workouts
        .map((w) => DateTime(w.completedAt.year, w.completedAt.month, w.completedAt.day))
        .toSet();
    var cursor = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    if (!dayKeys.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    var streak = 0;
    while (dayKeys.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  double get totalVolumeAllTime => _workouts.fold(0.0, (s, w) => s + w.totalVolume);

  Map<String, double> get todayNutritionTotals {
    final now = DateTime.now();
    double cal = 0, pro = 0, carb = 0, fat = 0;
    for (final m in _meals) {
      if (m.consumedAt.year == now.year &&
          m.consumedAt.month == now.month &&
          m.consumedAt.day == now.day) {
        cal += m.calories;
        pro += m.protein;
        carb += m.carbs;
        fat += m.fat;
      }
    }
    return {'calories': cal, 'protein': pro, 'carbs': carb, 'fat': fat};
  }

  // ---- LOGGING ACTIONS (OFFLINE-FIRST + QUEUE) ----
  Future<void> logWorkout(WorkoutSessionRecord session) async {
    await _db.upsertWorkout(session);
    _workouts = [session, ..._workouts];

    // Update PRs locally immediately
    for (final ex in session.exercises) {
      for (final s in ex.sets) {
        if (!s.completed || s.weight <= 0) continue;
        final existing = _personalRecords[ex.exerciseName];
        if (existing == null || s.weight > existing.maxWeight || (s.weight == existing.maxWeight && s.reps > existing.maxReps)) {
          final pr = PersonalRecord(
            exerciseName: ex.exerciseName,
            maxWeight: s.weight,
            maxReps: s.reps,
            achievedAt: session.completedAt,
          );
          _personalRecords[ex.exerciseName] = pr;
          await _db.upsertPR(pr);
        }
      }
    }

    if (isCloudUser && _isOnline) {
      try {
        final res = await _api.createWorkout(session.toApiPayload());
        final remote = WorkoutSessionRecord.fromJson(Map<String, dynamic>.from((res['workout'] as Map?) ?? {}));
        await _db.upsertWorkout(WorkoutSessionRecord(
          localId: session.localId,
          remoteId: remote.remoteId,
          title: session.title,
          category: session.category,
          muscle: session.muscle,
          durationMinutes: session.durationMinutes,
          calories: session.calories,
          totalVolume: session.totalVolume,
          exercises: session.exercises,
          completedAt: session.completedAt,
          synced: true,
        ));
        _workouts = await _db.getWorkouts();
      } catch (_) {
        await _db.enqueueSync('workout', session.localId, session.toApiPayload());
      }
    } else if (isCloudUser) {
      await _db.enqueueSync('workout', session.localId, session.toApiPayload());
    }

    _pendingSyncCount = await _db.getSyncQueueCount();
    notifyListeners();
  }

  Future<void> quickLogExerciseSet(ExerciseItem exercise, double weight, int reps) async {
    final now = DateTime.now();
    final session = WorkoutSessionRecord(
      localId: 'quick-${now.millisecondsSinceEpoch}',
      title: 'Quick Set: ${exercise.name}',
      category: exercise.type,
      muscle: exercise.muscleGroup,
      durationMinutes: 5,
      calories: 35,
      totalVolume: weight * reps,
      completedAt: now,
      exercises: [
        WorkoutExerciseLog(
          exerciseName: exercise.name,
          muscle: exercise.muscleGroup,
          category: exercise.type,
          sets: [ExerciseSetLog(reps: reps, weight: weight, restSeconds: 60)],
        ),
      ],
    );
    await logWorkout(session);
  }

  Future<void> savePlan(WorkoutPlanRecord plan) async {
    await _db.upsertPlan(plan);
    _plans = await _db.getPlans();

    if (isCloudUser && _isOnline) {
      try {
        final res = await _api.createPlan(plan.toApiPayload());
        final remote = WorkoutPlanRecord.fromJson(Map<String, dynamic>.from((res['plan'] as Map?) ?? {}));
        await _db.upsertPlan(WorkoutPlanRecord(
          localId: plan.localId,
          remoteId: remote.remoteId,
          name: plan.name,
          description: plan.description,
          category: plan.category,
          exercises: plan.exercises,
          updatedAt: plan.updatedAt,
          synced: true,
        ));
        _plans = await _db.getPlans();
      } catch (_) {
        await _db.enqueueSync('plan', plan.localId, plan.toApiPayload());
      }
    } else if (isCloudUser) {
      await _db.enqueueSync('plan', plan.localId, plan.toApiPayload());
    }

    _pendingSyncCount = await _db.getSyncQueueCount();
    notifyListeners();
  }

  Future<void> deletePlan(WorkoutPlanRecord plan) async {
    await _db.deletePlan(plan.localId);
    _plans = await _db.getPlans();
    if (isCloudUser && _isOnline && plan.remoteId != null) {
      unawaited(_api.deletePlan(plan.remoteId!).catchError((_) {}));
    }
    notifyListeners();
  }

  Future<void> logMeal(MealLogRecord meal) async {
    await _db.upsertMeal(meal);
    _meals = [meal, ..._meals];

    if (isCloudUser && _isOnline) {
      try {
        final res = await _api.createMeal(meal.toApiPayload());
        final remoteData = Map<String, dynamic>.from((res['data'] as Map?) ?? {});
        await _db.upsertMeal(MealLogRecord(
          localId: meal.localId,
          remoteId: (remoteData['_id'] ?? remoteData['id'])?.toString(),
          name: meal.name,
          calories: meal.calories,
          protein: meal.protein,
          carbs: meal.carbs,
          fat: meal.fat,
          mealType: meal.mealType,
          consumedAt: meal.consumedAt,
          synced: true,
        ));
        _meals = await _db.getMeals();
      } catch (_) {
        await _db.enqueueSync('meal', meal.localId, meal.toApiPayload());
      }
    } else if (isCloudUser) {
      await _db.enqueueSync('meal', meal.localId, meal.toApiPayload());
    }

    _pendingSyncCount = await _db.getSyncQueueCount();
    notifyListeners();
  }

  Future<void> deleteMeal(MealLogRecord meal) async {
    await _db.deleteMeal(meal.localId);
    _meals = await _db.getMeals();
    if (isCloudUser && _isOnline && meal.remoteId != null) {
      unawaited(_api.deleteMeal(meal.remoteId!).catchError((_) {}));
    }
    notifyListeners();
  }

  Future<void> updateNutritionTargets(NutritionTargets targets) async {
    _nutritionTargets = targets;
    await _db.setKV('nutrition_targets', jsonEncode(targets.toJson()));
    notifyListeners();
    if (isCloudUser && _isOnline) {
      unawaited(_api.updateNutritionTargets(targets.toJson()).catchError((_) {}));
    }
  }

  Future<void> logBodyMetric(BodyMetricRecord metric) async {
    await _db.upsertBodyMetric(metric);
    _bodyMetrics = [metric, ..._bodyMetrics];

    if (isCloudUser && _isOnline) {
      try {
        final res = await _api.createBodyMetric(metric.toApiPayload());
        final remote = Map<String, dynamic>.from((res['metric'] as Map?) ?? {});
        await _db.upsertBodyMetric(BodyMetricRecord(
          localId: metric.localId,
          remoteId: remote['_id']?.toString(),
          weight: metric.weight,
          bodyFatPercentage: metric.bodyFatPercentage,
          notes: metric.notes,
          date: metric.date,
          synced: true,
        ));
        _bodyMetrics = await _db.getBodyMetrics();
      } catch (_) {
        await _db.enqueueSync('body_metric', metric.localId, metric.toApiPayload());
      }
    } else if (isCloudUser) {
      await _db.enqueueSync('body_metric', metric.localId, metric.toApiPayload());
    }

    _pendingSyncCount = await _db.getSyncQueueCount();
    notifyListeners();
  }

  Future<void> toggleFavorite(String exerciseName) async {
    final next = !_favorites.contains(exerciseName);
    if (next) {
      _favorites.add(exerciseName);
    } else {
      _favorites.remove(exerciseName);
    }
    notifyListeners();
    await _db.setFavorite(exerciseName, next);
  }

  // ---- REAL-TIME CHAT & COMMUNITY ----
  Future<void> switchChatRoom(String room) async {
    if (_activeChatRoom != room) {
      _socket.leaveRoom(_activeChatRoom);
      _activeChatRoom = room;
      _socket.joinRoom(room);
    }
    _chatByRoom[room] = await _db.getChatMessages(room);
    notifyListeners();
    if (isCloudUser && _isOnline) {
      await loadChatRoomMessages(room);
    }
  }

  Future<void> loadChatRoomMessages(String room) async {
    if (!isCloudUser || !_isOnline) return;
    try {
      final list = await _api.fetchChatMessages(room);
      final parsed = list.map((e) => ChatMessageRecord.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      for (final m in parsed) {
        await _db.upsertChatMessage(m);
      }
      _chatByRoom[room] = await _db.getChatMessages(room);
      notifyListeners();
    } catch (_) {}
  }

  void emitTyping(String room, bool isTyping) {
    if (!isCloudUser || !_isOnline || _currentUser == null) return;
    _socket.sendTyping(room, _currentUser!.name, isTyping);
  }

  Future<void> sendChatMessage(String room, String text, {String type = 'text'}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final user = _currentUser ?? UserProfile.offlineGuest();
    final clientId = 'msg-${DateTime.now().millisecondsSinceEpoch}-${user.id}';
    final localMsg = ChatMessageRecord(
      localId: clientId,
      room: room,
      senderId: user.id,
      senderName: user.name,
      message: trimmed,
      messageType: type,
      createdAt: DateTime.now(),
      pending: !isCloudUser || !_isOnline,
    );

    await _db.upsertChatMessage(localMsg);
    final current = List<ChatMessageRecord>.from(_chatByRoom[room] ?? const []);
    current.add(localMsg);
    _chatByRoom[room] = current;
    notifyListeners();

    if (isCloudUser && _isOnline) {
      if (_socket.isConnected) {
        _socket.sendChatMessage(
          room: room,
          message: trimmed,
          senderName: user.name,
          clientMessageId: clientId,
          messageType: type,
          onAck: (ok) async {
            if (!ok) {
              try {
                await _api.sendChatMessageRest(localMsg.toJson());
              } catch (_) {
                await _db.enqueueSync('chat', clientId, localMsg.toJson());
                _pendingSyncCount = await _db.getSyncQueueCount();
                notifyListeners();
              }
            }
          },
        );
      } else {
        try {
          final res = await _api.sendChatMessageRest(localMsg.toJson());
          final saved = ChatMessageRecord.fromJson(Map<String, dynamic>.from((res['data'] as Map?) ?? {}));
          await _db.upsertChatMessage(saved);
          _chatByRoom[room] = await _db.getChatMessages(room);
          notifyListeners();
        } catch (_) {
          await _db.enqueueSync('chat', clientId, localMsg.toJson());
          _pendingSyncCount = await _db.getSyncQueueCount();
          notifyListeners();
        }
      }
    } else if (isCloudUser) {
      await _db.enqueueSync('chat', clientId, localMsg.toJson());
      _pendingSyncCount = await _db.getSyncQueueCount();
      notifyListeners();
    }
  }

  Future<void> loadCommunityPosts() async {
    _communityPosts = await _db.getCommunityPosts();
    notifyListeners();
    if (!isCloudUser || !_isOnline) return;
    try {
      final list = await _api.fetchPosts();
      final uid = _currentUser?.id;
      for (final raw in list) {
        final p = CommunityPostRecord.fromJson(Map<String, dynamic>.from(raw as Map), currentUserId: uid);
        await _db.upsertCommunityPost(p);
      }
      _communityPosts = await _db.getCommunityPosts();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> createCommunityPost(String content, String category) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    final user = _currentUser ?? UserProfile.offlineGuest();
    final localId = 'post-${DateTime.now().millisecondsSinceEpoch}';
    final localPost = CommunityPostRecord(
      localId: localId,
      authorName: user.name,
      category: category,
      content: trimmed,
      likesCount: 0,
      createdAt: DateTime.now(),
      pending: !isCloudUser || !_isOnline,
    );
    await _db.upsertCommunityPost(localPost);
    _communityPosts = [localPost, ..._communityPosts];
    notifyListeners();

    if (isCloudUser && _isOnline) {
      try {
        await _api.createPost(trimmed, category);
        await loadCommunityPosts();
      } catch (_) {
        await _db.enqueueSync('post', localId, {'content': trimmed, 'category': category});
      }
    } else if (isCloudUser) {
      await _db.enqueueSync('post', localId, {'content': trimmed, 'category': category});
    }
    _pendingSyncCount = await _db.getSyncQueueCount();
    notifyListeners();
  }

  // ---- FLUSH SYNC QUEUE & REFRESH FROM CLOUD ----
  Future<void> refreshAndSyncAll() async {
    if (!isCloudUser || !_isOnline || _isSyncing) return;
    _isSyncing = true;
    notifyListeners();

    try {
      final queue = await _db.getSyncQueue();
      for (final item in queue) {
        final rowId = item['id'] as int;
        final type = item['entity_type'] as String;
        final payload = Map<String, dynamic>.from(jsonDecode(item['payload_json'] as String) as Map);
        try {
          switch (type) {
            case 'workout':
              await _api.createWorkout(payload);
              break;
            case 'plan':
              await _api.createPlan(payload);
              break;
            case 'meal':
              await _api.createMeal(payload);
              break;
            case 'body_metric':
              await _api.createBodyMetric(payload);
              break;
            case 'chat':
              await _api.sendChatMessageRest(payload);
              break;
            case 'post':
              await _api.createPost((payload['content'] ?? '').toString(), (payload['category'] ?? 'General').toString());
              break;
          }
          await _db.removeSyncItem(rowId);
        } catch (_) {}
      }

      // Refresh remote state cleanly into local SQLite
      try {
        final remoteWorkouts = await _api.fetchWorkouts();
        for (final raw in remoteWorkouts) {
          await _db.upsertWorkout(WorkoutSessionRecord.fromJson(Map<String, dynamic>.from(raw as Map)));
        }
      } catch (_) {}

      try {
        final remotePrs = await _api.fetchPRs();
        for (final raw in remotePrs) {
          final pr = PersonalRecord.fromJson(Map<String, dynamic>.from(raw as Map));
          if (pr.exerciseName.isNotEmpty) await _db.upsertPR(pr);
        }
      } catch (_) {}

      try {
        final remotePlans = await _api.fetchPlans();
        for (final raw in remotePlans) {
          await _db.upsertPlan(WorkoutPlanRecord.fromJson(Map<String, dynamic>.from(raw as Map)));
        }
      } catch (_) {}

      try {
        final remoteMeals = await _api.fetchMeals();
        for (final raw in remoteMeals) {
          await _db.upsertMeal(MealLogRecord.fromJson(Map<String, dynamic>.from(raw as Map)));
        }
      } catch (_) {}

      try {
        final remoteMetrics = await _api.fetchBodyMetrics();
        for (final raw in remoteMetrics) {
          await _db.upsertBodyMetric(BodyMetricRecord.fromJson(Map<String, dynamic>.from(raw as Map)));
        }
      } catch (_) {}

      await loadChatRoomMessages(_activeChatRoom);
      await loadCommunityPosts();
      await _loadFromLocalDb();
    } finally {
      _isSyncing = false;
      _pendingSyncCount = await _db.getSyncQueueCount();
      notifyListeners();
    }
  }

  Future<void> clearLocalCache() async {
    await _db.clearAllUserData();
    await _loadFromLocalDb();
    await _seedStarterPlansIfEmpty();
    notifyListeners();
  }

  @override
  void dispose() {
    _connSub?.cancel();
    _socket.disconnect();
    super.dispose();
  }
}
