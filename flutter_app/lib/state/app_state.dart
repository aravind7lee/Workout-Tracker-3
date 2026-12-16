import '../services/workout_sounds.dart';
import 'package:crypto/crypto.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/legends_data.dart';
import 'live_workout.dart';
import 'workout_start.dart';
import '../services/workout_platform.dart';
import '../models/app_models.dart';
import '../models/pr_capsule.dart';
import '../models/workout_tip.dart';
import '../services/api_service.dart';
import '../services/fcm_service.dart';
import '../services/gps_tracker_service.dart';
import '../services/grind_haptics.dart';
import '../services/gym_arrival.dart';
import '../services/local_db.dart';
import '../services/moderation_filter.dart';
import '../services/socket_service.dart';
import '../services/step_tracker_service.dart';
import '../services/workout_reminders.dart';

class AppState extends ChangeNotifier {
  final LocalDb _db = LocalDb.instance;
  final ApiService _api = ApiService.instance;
  final SocketService _socket = SocketService.instance;
  final StepTrackerService _steps = StepTrackerService.instance;
  final GpsTrackerService _gps = GpsTrackerService.instance;
  final FcmService _fcm = FcmService.instance;

  bool _reduceTransparency = false;
  bool get reduceTransparency => _reduceTransparency;

  Future<void> setReduceTransparency(bool value) async {
    _reduceTransparency = value;
    notifyListeners();
    await (await SharedPreferences.getInstance())
        .setBool('reduce_transparency', value);
  }

  ThemeMode _themeMode = ThemeMode.dark;
  UserProfile? _currentUser;
  UserSettingsRecord _settings = const UserSettingsRecord();
  String? _token;
  bool _initialized = false;
  bool _isOnline = true;
  bool _socketConnected = false;
  bool _isSyncing = false;
  bool _syncHadErrors = false;
  Future<void>? _activeSync;
  Timer? _socketSyncTimer;
  Timer? _cloudFlushTimer;
  Timer? _cloudPullTimer;
  Timer? _syncWatchdog;
  bool _cloudFlushing = false;
  bool _foreground = true;
  DateTime? _lastAccountRefresh;
  final _cloudApplied = <String>{};
  Timer? _dayRolloverTimer;
  Timer? _stepUploadTimer;
  bool _dailyStepTracking = false;
  bool _changingDailyStepTracking = false;
  bool _uploadingSteps = false;
  DateTime? _cardioStepSegmentStarted;
  DateTime? _cardioStartedAt;
  DateTime? get cardioStartedAt => _cardioStartedAt;
  int? get cardioTotalSeconds => _cardioStartedAt == null
      ? null
      : DateTime.now().difference(_cardioStartedAt!).inSeconds.clamp(0, 86400);
  bool _savingCheckIn = false;
  int _onlineAthletes = 1;
  int _pendingSyncCount = 0;
  String _activeChatRoom = 'general';

  List<ExerciseItem> _exercises = [];
  List<ExerciseItem> _customExercises = const [];
  List<FoodCatalogItem> _foodCatalog = [];
  List<Map<String, dynamic>> _splitsCatalog = [];

  List<WorkoutSessionRecord> _workouts = [];
  List<WorkoutPlanRecord> _plans = [];
  List<CustomSplitRecord> _customSplits = [];
  Set<int> _favoriteSplitIds = {};
  List<MealLogRecord> _meals = [];
  List<MealTemplateRecord> _mealTemplates = [];
  NutritionTargets _nutritionTargets = const NutritionTargets();
  bool _hasSavedCalorieTarget = false;
  HydrationRecord _todayHydration =
      HydrationRecord(dateKey: _dateKeyFor(DateTime.now()));
  List<BodyMetricRecord> _bodyMetrics = [];
  Map<String, PersonalRecord> _personalRecords = {};
  Set<String> _favorites = {};
  final Map<String, List<ExerciseReviewRecord>> _reviewsByExercise = {};

  List<AchievementRecord> _achievements = [];
  Map<String, dynamic>? _intelligenceData;
  Map<String, dynamic>? _todaysSuggestion;
  WeeklyProgressReportRecord? _weeklyReport;
  Set<String> _streakCheckInDates = {};

  final Map<String, List<ChatMessageRecord>> _chatByRoom = {
    'general': [],
    'prs': [],
    'nutrition': [],
    'form-check': [],
  };
  List<ChatRoomInfo> _chatRooms = const [
    ChatRoomInfo(
      id: 'general',
      name: 'General',
      description: 'Daily training talk & community check-ins',
    ),
    ChatRoomInfo(
      id: 'prs',
      name: 'PRs & Wins',
      description: 'Celebrate personal records & milestones',
    ),
    ChatRoomInfo(
      id: 'nutrition',
      name: 'Nutrition',
      description: 'Macros, meal prep & hydration tips',
    ),
    ChatRoomInfo(
      id: 'form-check',
      name: 'Form Check',
      description: 'Technique cues & lifting feedback',
    ),
  ];
  final Map<String, Set<String>> _typingUsersByRoom = {};
  final Map<String, bool> _chatHasMoreByRoom = {};
  final Map<String, bool> _chatLoadingByRoom = {};
  final Map<String, bool> _chatLoadingMoreByRoom = {};
  final Map<String, String?> _chatErrorByRoom = {};
  final Map<String, int> _chatUnreadByRoom = {};
  final Map<String, int> _chatLastReadMs = {};
  String? _openConversationRoom;
  final Map<String, DirectConversation> _conversations = {};
  DateTime? _lastChatSubmitAt;
  String? _lastChatSubmitKey;

  List<DailyStepRecord> _dailySteps = [];
  List<CardioSessionRecord> _cardioSessions = [];
  int _dailyStepGoal = 8000;
  List<CommunityPostRecord> _communityPosts = [];
  Set<String> _blockedUserIds = {};
  bool _communityLoading = false;
  String? _communityError;

  // Persistent live cardio session state (survives tab switches, backgrounding & restarts)
  String _cardioActivityType = 'Walking';
  String _cardioIntensity = 'Moderate';
  bool _cardioTrackGps = false;
  bool _cardioHasActiveSession = false;
  bool _cardioRunning = false;
  final Stopwatch _cardioClock = Stopwatch();
  int _cardioAccumulatedMs = 0;
  Timer? _cardioTicker;
  Timer? _chatExpiryTimer;
  bool _cardioBusy = false;
  int _cardioSteps = 0;
  String? _cardioRecordingId;
  Future<void> _dailyStepWrites = Future<void>.value();
  Future<void> _cardioDraftWrites = Future<void>.value();

  bool get cardioBusy => _cardioBusy;
  int get cardioSteps => _cardioSteps;
  String? get cardioRecordingId => _cardioRecordingId;
  bool get cardioUsesSteps => const {
        'Walking',
        'Running',
        'Trail Run',
        'Hiking',
        'Jump Rope',
      }.contains(_cardioActivityType);
  NotificationRouteTarget? _pendingNotificationRoute;
  int _registeredDevicesCount = 0;
  bool? _backendFcmConfigured;

  StreamSubscription<List<ConnectivityResult>>? _connSub;

  ThemeMode get themeMode => _themeMode;
  bool get isDark => _themeMode == ThemeMode.dark;
  UserProfile? get currentUser => _currentUser;
  UserSettingsRecord get settings => _settings;
  bool get isLoggedIn => _currentUser != null;
  bool get isCloudUser =>
      _currentUser != null &&
      !_currentUser!.isOfflineGuest &&
      (_token?.isNotEmpty ?? false);
  bool get initialized => _initialized;
  bool get isOnline => _isOnline;
  bool get socketConnected => _socketConnected;
  bool get isSyncing => _isSyncing;
  bool get syncIsCurrent => !_syncHadErrors && _pendingSyncCount == 0;
  int get onlineAthletes => _onlineAthletes;
  int get pendingSyncCount => _pendingSyncCount;
  String get activeChatRoom => _activeChatRoom;
  List<ChatRoomInfo> get chatRooms => _chatRooms;

  List<ExerciseItem> get exercises => _customExercises.isEmpty
      ? _exercises
      : [..._exercises, ..._customExercises];
  List<ExerciseItem> get customExercises => List.unmodifiable(_customExercises);
  List<FoodCatalogItem> get foodCatalog => _foodCatalog;
  List<Map<String, dynamic>> get splitsCatalog => _splitsCatalog;
  List<WorkoutSessionRecord> get workouts => _workouts;
  List<WorkoutPlanRecord> get plans => _plans;
  List<CustomSplitRecord> get customSplits => _customSplits;
  Set<int> get favoriteSplitIds => _favoriteSplitIds;
  List<MealLogRecord> get meals => _meals;
  List<MealTemplateRecord> get mealTemplates => _mealTemplates;
  NutritionTargets get nutritionTargets => _nutritionTargets;
  double? get savedCalorieTarget =>
      _hasSavedCalorieTarget ? _nutritionTargets.calories : null;
  HydrationRecord get todayHydration => _todayHydration;
  List<BodyMetricRecord> get bodyMetrics => _bodyMetrics;
  Map<String, PersonalRecord> get personalRecords => _personalRecords;
  Set<String> get favorites => _favorites;
  Set<String> get blockedUserIds => Set.unmodifiable(_blockedUserIds);
  List<CommunityPostRecord> get communityPosts => _communityPosts
      .where((p) => p.authorId.isEmpty || !_blockedUserIds.contains(p.authorId))
      .toList(growable: false);
  bool get communityLoading => _communityLoading;
  String? get communityError => _communityError;
  List<AchievementRecord> get achievements => _achievements;
  Map<String, dynamic>? get intelligenceData => _intelligenceData;
  Map<String, dynamic>? get todaysSuggestion => _todaysSuggestion;
  WeeklyProgressReportRecord? get weeklyReport => _weeklyReport;
  Set<String> get streakCheckInDates => _streakCheckInDates;

  // Cardio & Step Tracking Getters
  List<DailyStepRecord> get dailySteps => _dailySteps;
  List<CardioSessionRecord> get cardioSessions => _cardioSessions;
  int get dailyStepGoal => _dailyStepGoal;
  bool get dailyStepTracking => _dailyStepTracking;
  bool get canTrackDailySteps => _steps.supported;
  bool get changingDailyStepTracking => _changingDailyStepTracking;
  StepSensorStatus get stepSensorStatus => _steps.status;
  String? get stepSensorDetail => _steps.statusDetail;
  String get pedestrianStatus => _steps.pedestrianStatus;
  DateTime? get lastStepSensorEventAt => _steps.lastSensorEventAt;

  // Push Notifications (FCM) Getters
  FcmStatus get fcmStatus => _fcm.status;
  String? get fcmStatusDetail => _fcm.statusDetail;
  String? get fcmTokenPreview => _fcm.maskedTokenPreview;
  int get registeredDevicesCount => _registeredDevicesCount;
  bool? get backendFcmConfigured => _backendFcmConfigured;
  NotificationRouteTarget? get pendingNotificationRoute =>
      _pendingNotificationRoute;

  // Live Cardio Session & GPS Getters
  String get cardioActivityType => _cardioActivityType;
  String get cardioIntensity => _cardioIntensity;
  bool _cardioAutoPause = false;
  bool get cardioTrackGps => _cardioTrackGps;
  bool get cardioAutoPause => _cardioAutoPause;
  // Auto-pause trusts either signal: GPS movement or recent sensor steps, so
  // losing the GPS fix (or switching Location off) no longer freezes the
  // clock and the step count while the athlete keeps moving.
  DateTime? _cardioLastStepAt;
  int _cardioMovingMs = 0;
  DateTime? _cardioLastTickAt;
  bool get _cardioMovingNow =>
      _gps.movingNow ||
      (_cardioLastStepAt != null &&
          DateTime.now().difference(_cardioLastStepAt!) <
              const Duration(seconds: 8));
  bool get cardioAutoPaused =>
      _cardioAutoPause &&
      _cardioTrackGps &&
      _cardioRunning &&
      !_cardioMovingNow;

  void _tickCardioMovingTime() {
    final now = DateTime.now();
    final last = _cardioLastTickAt;
    _cardioLastTickAt = now;
    if (last == null || !_cardioRunning || !_cardioMovingNow) return;
    final delta = now.difference(last).inMilliseconds;
    _cardioMovingMs += delta.clamp(0, 5000);
  }

  CardioRoutePoint? get gpsLivePosition => _gps.livePosition;

  Future<CardioRoutePoint?> lastKnownCardioLocation() =>
      _gps.lastKnownLocation();

  /// Device Location switched on (`true`) or off (`false`).
  Stream<bool> get gpsServiceChanges => _gps.serviceChanges;

  void markGpsServiceDisabled() => _gps.markServiceDisabled();

  void setCardioAutoPause(bool enabled) {
    if (_cardioHasActiveSession || _cardioBusy) return;
    _cardioAutoPause = enabled;
    notifyListeners();
  }

  bool get cardioHasActiveSession => _cardioHasActiveSession;
  bool get cardioRunning => _cardioRunning;
  GpsTrackerStatus get gpsStatus => _gps.status;
  String? get gpsStatusDetail => _gps.statusDetail;
  bool get gpsSupportedPlatform => _gps.isSupportedPlatform;
  double get gpsDistanceKm => _gps.distanceKm;
  final _recentCardioSteps = <DateTime>[];

  int? get cardioCadence {
    final cutoff = DateTime.now().subtract(const Duration(seconds: 30));
    final count =
        _recentCardioSteps.where((step) => !step.isBefore(cutoff)).length;
    return count < 2 ? null : count * 2;
  }

  int get gpsMovingSeconds => _gps.movingSeconds.round();

  bool markCardioLap() {
    if (!_cardioRunning || !_cardioTrackGps || !_gps.markLap()) return false;
    unawaited(_persistActiveCardioSession());
    notifyListeners();
    return true;
  }

  double? get gpsAccuracyMeters => _gps.lastAccuracyMeters;
  double? get gpsSpeedMps => _gps.lastSpeedMps;
  List<CardioRoutePoint> get gpsRoutePoints =>
      List.unmodifiable(_gps.routePoints);

  int get _recordedCardioMs =>
      (_cardioAccumulatedMs + _cardioClock.elapsedMilliseconds)
          .clamp(0, 86400000);

  int get cardioElapsedSeconds => _cardioAutoPause && _cardioTrackGps
      ? math
          .max(_cardioMovingMs ~/ 1000, _gps.movingSeconds.floor())
          .clamp(0, _recordedCardioMs ~/ 1000)
      : _recordedCardioMs ~/ 1000;

  double get dailyStepProgress =>
      (todayStepRecord.measuredSteps / _dailyStepGoal).clamp(0.0, 1.0);

  DailyStepRecord get todayStepRecord {
    final key = _dateKeyFor(DateTime.now());
    for (final rec in _dailySteps) {
      if (rec.dateKey == key) return rec;
    }
    return DailyStepRecord(
      dateKey: key,
      goalSteps: _dailyStepGoal,
      source: 'device_sensor',
      updatedAt: DateTime.now(),
    );
  }

  int get totalUnreadChatCount =>
      _chatUnreadByRoom.values.fold<int>(0, (s, v) => s + v);
  int unreadCountForRoom(String room) => _chatUnreadByRoom[room] ?? 0;
  int get unreadDirectCount => _chatUnreadByRoom.entries
      .where((e) => e.key.startsWith('dm:'))
      .fold<int>(0, (s, e) => s + e.value);
  int get unreadChannelCount => totalUnreadChatCount - unreadDirectCount;

  /// Private conversations, most recent first.
  List<DirectConversation> get conversations {
    final list = _conversations.values
        .where((c) => !_blockedUserIds.contains(c.peerId))
        .toList()
      ..sort((a, b) => b.lastAt.compareTo(a.lastAt));
    return list;
  }

  DirectConversation? conversationFor(String room) => _conversations[room];

  String directRoomWith(String peerId) {
    final ids = [_currentUser?.id ?? '', peerId]..sort();
    return 'dm:${ids[0]}:${ids[1]}';
  }

  Future<void> loadConversations() async {
    if (!isCloudUser || !_isOnline) return;
    final viewer = _currentUser?.id;
    try {
      final rows = await _api.fetchConversations();
      if (_currentUser?.id != viewer) return;
      for (final row in rows) {
        final room = row['room']?.toString() ?? '';
        if (!room.startsWith('dm:') || !_canAccessChatRoom(room)) continue;
        final last = row['lastMessage'] is Map
            ? Map<String, dynamic>.from(row['lastMessage'] as Map)
            : const <String, dynamic>{};
        final lastAt = DateTime.tryParse('${last['createdAt']}')?.toLocal() ??
            DateTime.now();
        _conversations[room] = DirectConversation(
          room: room,
          peerId: row['peerId']?.toString() ?? '',
          peerName: row['peerName']?.toString() ?? 'Athlete',
          lastMessage: _previewText(
              last['message']?.toString() ?? '', last['messageType']),
          lastAt: lastAt,
          lastFromMe: last['sender']?.toString() == viewer,
        );
        if (!_chatLastReadMs.containsKey(room)) {
          _chatLastReadMs[room] =
              int.tryParse(await _db.getKV('chat_last_read_$room') ?? '') ?? 0;
        }
        if (_openConversationRoom == room) {
          _chatUnreadByRoom[room] = 0;
        } else {
          final lastRead = _chatLastReadMs[room] ?? 0;
          _chatUnreadByRoom[room] = ((row['incoming'] as List?) ?? const [])
              .whereType<num>()
              .where((ms) => ms > lastRead)
              .length;
        }
      }
      notifyListeners();
    } catch (error) {
      debugPrint('Could not load conversations: $error');
    }
  }

  static String _previewText(String text, Object? type) => switch (type) {
        'pr' => 'Shared a personal record',
        'workout' => 'Shared a workout',
        _ => text.split('\n').first,
      };

  void _touchConversation(ChatMessageRecord m, {String? peerName}) {
    if (!m.room.startsWith('dm:')) return;
    final me = _currentUser?.id;
    final peerId = m.room
        .split(':')
        .skip(1)
        .firstWhere((id) => id != me, orElse: () => '');
    final existing = _conversations[m.room];
    if (existing != null && existing.lastAt.isAfter(m.createdAt)) return;
    _conversations[m.room] = DirectConversation(
      room: m.room,
      peerId: peerId,
      peerName: m.senderId != me
          ? m.senderName
          : (peerName ?? existing?.peerName ?? 'Athlete'),
      lastMessage: _previewText(m.message, m.messageType),
      lastAt: m.createdAt,
      lastFromMe: m.senderId == me,
    );
  }

  /// Registers a conversation the user opened from the directory so it shows
  /// in the chat list with the right name before the first message.
  void rememberConversationPeer(String room, String peerName) {
    final existing = _conversations[room];
    if (existing != null) {
      if (existing.peerName != peerName) {
        _conversations[room] = existing.copyWith(peerName: peerName);
      }
      return;
    }
    _pendingPeerNames[room] = peerName;
  }

  final Map<String, String> _pendingPeerNames = {};
  String? peerNameForRoom(String room) =>
      _conversations[room]?.peerName ?? _pendingPeerNames[room];
  bool chatHasMore(String room) => _chatHasMoreByRoom[room] ?? false;
  bool isChatLoading(String room) => _chatLoadingByRoom[room] == true;
  bool isChatLoadingMore(String room) => _chatLoadingMoreByRoom[room] == true;
  String? chatErrorForRoom(String room) => _chatErrorByRoom[room];

  List<ExerciseReviewRecord> reviewsForExercise(String exerciseId) =>
      _reviewsByExercise[exerciseId] ?? const [];

  bool _canAccessChatRoom(String room) {
    final userId = _currentUser?.id;
    return userId != null &&
        (!room.startsWith('dm:') || room.split(':').skip(1).contains(userId));
  }

  List<ChatMessageRecord> messagesForRoom(String room) {
    if (!_canAccessChatRoom(room)) return const [];
    final cutoff = DateTime.now().subtract(chatRetention);
    return (_chatByRoom[room] ?? const [])
        .where((message) =>
            message.createdAt.isAfter(cutoff) &&
            !_blockedUserIds.contains(message.senderId))
        .toList(growable: false);
  }

  List<String> typingForRoom(String room) =>
      (_typingUsersByRoom[room] ?? const {}).toList();

  static String _dateKeyFor(DateTime dt) {
    final l = dt.toLocal();
    return '${l.year}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')}';
  }

  Future<void> bootstrap() async {
    if (_initialized) return;

    final prefs = await SharedPreferences.getInstance();
    _dailyStepTracking = prefs.getBool('daily_steps_tracking') ?? false;
    _reduceTransparency = prefs.getBool('reduce_transparency') ?? false;
    _ghostLifter = prefs.getBool('workout_ghost_lifter') ?? true;
    _seenWorkoutTips = (prefs.getStringList('workout_seen_tips') ?? [])
        .map((key) => WorkoutTip.values.asNameMap()[key])
        .whereType<WorkoutTip>()
        .toSet();
    _restCue =
        RestCue.values.asNameMap()[prefs.getString('workout_rest_cue')] ??
            RestCue.tone;
    final savedTheme = prefs.getString('theme') ?? 'dark';
    _themeMode = savedTheme == 'light' ? ThemeMode.light : ThemeMode.dark;

    _token = prefs.getString('auth_token');
    final savedUserJson = prefs.getString('auth_user');
    if (savedUserJson != null && savedUserJson.isNotEmpty) {
      try {
        final saved = UserProfile.fromJson(
            jsonDecode(savedUserJson) as Map<String, dynamic>);
        _currentUser = !saved.onboardingCompleted &&
                (prefs.getStringList(_onboardedKey) ?? const [])
                    .contains(saved.id)
            ? saved.copyWith(onboardingCompleted: true)
            : saved;
      } catch (_) {}
    }

    _api.setToken(_token);
    _api.onTokenRefreshed = (newToken) async {
      _token = newToken;
      final p = await SharedPreferences.getInstance();
      await p.setString('auth_token', newToken);
    };

    await _loadBundledAssets();
    final legacyCheckIns = await _db.getKV('streak_checkin_dates');
    if (legacyCheckIns != null &&
        legacyCheckIns.isNotEmpty &&
        await _db.getKV(_checkInStorageKey) == null) {
      await _db.setKV(_checkInStorageKey, legacyCheckIns);
      await _db.setKV('streak_checkin_dates', '');
    }
    await _loadFromLocalDb();
    await _seedStarterPlansIfEmpty();
    _recomputeOfflineDerivedInsights();

    _wireSocketListeners();
    _wireStepTracker();
    _wireGpsTracker();
    _wireFcmListeners();
    WorkoutPlatform.listenForActions();
    await _restoreActiveCardioSession();
    await _initConnectivity();
    // Rest is restored paused after process death.
    unawaited(_fcm.updateRestAlert(null));
    unawaited(_fcm.initialize());

    _initialized = true;
    unawaited(refreshWorkoutWidget());
    WorkoutPlatform.onWidgetWater = () => unawaited(takeWidgetWater());
    addListener(_scheduleHomeWidgets);
    unawaited(takeWidgetWater());
    _scheduleHomeWidgets();
    _scheduleDayRollover();
    unawaited(_resumeDailySteps());
    notifyListeners();
    unawaited(syncHydrationReminders());
    // A second device may have changed things while a message was missed.
    _syncWatchdog ??= Timer.periodic(const Duration(minutes: 2), (_) {
      if (_foreground) catchUpWithAccount();
    });

    if (isCloudUser && _isOnline) {
      unawaited(refreshAndSyncAll());
      unawaited(_syncFcmForCurrentSession(requestPermissionIfNeeded: false));
    }
  }

  Timer? _homeWidgetTimer;
  Map<String, Object>? _homeWidgetsSent;

  /// Today's numbers for the Steps, Water and Calories home-screen widgets.
  Map<String, Object> homeWidgetData([DateTime? at]) {
    final now = at ?? DateTime.now();
    final key = _dateKeyFor(now);
    final calories = _meals
        .where((meal) => _dateKeyFor(meal.consumedAt) == key)
        .fold<double>(0, (sum, meal) => sum + meal.calories);
    final hydration = _todayHydration.dateKey == key ? _todayHydration : null;
    return {
      'date': key,
      'steps': todayStepRecord.measuredSteps,
      'stepGoal': _dailyStepGoal,
      'water': hydration?.amountMl ?? 0,
      'waterGoal': _todayHydration.targetMl,
      'calories': calories.round(),
      'calorieGoal': _nutritionTargets.calories.round(),
    };
  }

  /// Sends widget numbers at most every 2 seconds, and only when they change.
  void _scheduleHomeWidgets() {
    if (!WorkoutPlatform.supported || _homeWidgetTimer?.isActive == true) {
      return;
    }
    _homeWidgetTimer = Timer(const Duration(seconds: 2), () {
      final data = homeWidgetData();
      if (mapEquals(data, _homeWidgetsSent)) return;
      _homeWidgetsSent = data;
      unawaited(WorkoutPlatform.invoke<void>('homeWidgets', data));
    });
  }

  bool _takingWidgetWater = false;

  /// Water logged with the widget's "+250 ml" while the app was closed.
  Future<void> takeWidgetWater() async {
    if (_takingWidgetWater || !WorkoutPlatform.supported) return;
    _takingWidgetWater = true;
    try {
      final pending = await WorkoutPlatform.invoke<int>('takeWidgetWater');
      if (pending != null && pending > 0) await addWaterMl(pending);
    } finally {
      _takingWidgetWater = false;
    }
  }

  Future<void> handleAppResumed() async {
    if (!_initialized) return;
    _foreground = true;
    _scheduleDayRollover();
    unawaited(refreshWorkoutWidget());
    unawaited(takeWidgetWater());
    _scheduleHomeWidgets();
    unawaited(syncHydrationReminders());
    unawaited(_resumeDailySteps());
    if (_cardioRunning) {
      _ensureCardioTicker();
      await _persistActiveCardioSession();
    }
    if (isCloudUser &&
        _isOnline &&
        !_socketConnected &&
        _token != null &&
        _token!.isNotEmpty) {
      _socket.connect(_token!);
    }
    if (isCloudUser) {
      unawaited(_syncFcmForCurrentSession(requestPermissionIfNeeded: false));
    }
    // Whatever other devices changed while this one was closed.
    catchUpWithAccount();
    notifyListeners();
  }

  Future<void> handleAppPaused() async {
    if (!_initialized) return;
    _foreground = false;
    _stepFlushTimer?.cancel();
    _stepFlushTimer = null;
    if (_pendingStepRecord case final pending?) {
      _pendingStepRecord = null;
      await _saveDailyStep(pending);
    }
    if (_cardioHasActiveSession) {
      await _persistActiveCardioSession();
    }
  }

  Future<void> _loadBundledAssets() async {
    try {
      final exRaw = await rootBundle.loadString('assets/data/exercises.json');
      final exList = jsonDecode(exRaw) as List;
      _exercises = exList
          .map(
              (e) => ExerciseItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {}

    try {
      final foodRaw = await rootBundle.loadString('assets/data/foods.json');
      final fList = jsonDecode(foodRaw) as List;
      _foodCatalog = fList
          .map((e) =>
              FoodCatalogItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {}

    try {
      final splitRaw = await rootBundle.loadString('assets/data/splits.json');
      final sList = jsonDecode(splitRaw) as List;
      _splitsCatalog =
          sList.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {}
  }

  String get _customExercisesKey =>
      'custom_exercises_${_currentUser?.id ?? 'device'}';

  Future<void> _loadCustomExercises() async {
    final key = _customExercisesKey;
    final raw = await _db.getKV(key);
    if (_customExercisesKey != key) return;
    try {
      final parsed = raw == null ? const [] : jsonDecode(raw) as List;
      _customExercises = [
        for (final row in parsed)
          ExerciseItem.fromJson(Map<String, dynamic>.from(row as Map)),
      ];
    } on FormatException {
      _customExercises = const [];
    } on TypeError {
      _customExercises = const [];
    }
  }

  Future<void> createCustomExercise(ExerciseItem exercise) async {
    final trimmed = exercise.name.trim().toLowerCase();
    if (trimmed.isEmpty ||
        exercises.any((item) => item.name.toLowerCase() == trimmed)) {
      throw ArgumentError('Exercise names must be unique and non-empty.');
    }
    final next = [..._customExercises, exercise];
    final key = _customExercisesKey;
    await _db.setKV(key, jsonEncode([for (final item in next) item.toJson()]));
    if (_customExercisesKey != key) return;
    _customExercises = next;
    unawaited(_cloudSave(
        'custom_exercise:${_cloudId(exercise.id)}', exercise.toJson()));
    notifyListeners();
  }

  Future<void> _loadFromLocalDb() async {
    await _loadCustomExercises();
    _workouts = await _db.getWorkouts();
    _plans = await _db.getPlans();
    _customSplits = await _db.getCustomSplits();
    _meals = await _db.getMeals();
    _mealTemplates = await _db.getMealTemplates();
    _todayHydration = await _db.getHydration(_dateKeyFor(DateTime.now()));
    _hydrationReminders = (await SharedPreferences.getInstance())
            .getBool('hydration_reminders') ??
        true;
    _bodyMetrics = await _db.getBodyMetrics();
    _personalRecords = await _db.getPersonalRecords();
    _favorites = await _db.getFavorites();
    _communityPosts = await _db.getCommunityPosts();
    _dailySteps = await _db.getDailySteps(limit: 366);
    _cardioSessions = await _db.getCardioSessions(limit: 100);
    try {
      _applyFeedbackPrefs(await _db.featureData(_currentUser?.id ?? 'device'));
    } catch (_) {}
    // The preference copy survives anything that touches the database.
    final savedGoal =
        (await SharedPreferences.getInstance()).getInt('daily_step_goal') ??
            int.tryParse(await _db.getKV('daily_step_goal') ?? '');
    if (savedGoal != null && savedGoal >= 1000 && savedGoal <= 100000) {
      _dailyStepGoal = savedGoal;
    }
    await _db.pruneExpiredChats();
    _chatExpiryTimer ??= Timer.periodic(
        const Duration(minutes: 1), (_) => unawaited(_pruneChats()));
    _pendingSyncCount = await _db.getSyncQueueCount();

    for (final roomInfo in _chatRooms) {
      final r = roomInfo.id;
      final msgs = await _db.getChatMessages(r);
      _chatByRoom[r] = msgs;
      final readRaw = await _db.getKV('chat_last_read_$r');
      final lastRead = int.tryParse(readRaw ?? '') ?? 0;
      _chatLastReadMs[r] = lastRead;
      if (lastRead > 0) {
        _chatUnreadByRoom[r] = msgs
            .where((m) => m.createdAt.millisecondsSinceEpoch > lastRead)
            .length;
      }
    }

    final targetsRaw = await _db.getKV('nutrition_targets');
    _hasSavedCalorieTarget = false;
    if (targetsRaw != null) {
      try {
        _nutritionTargets = NutritionTargets.fromJson(
            jsonDecode(targetsRaw) as Map<String, dynamic>);
        _hasSavedCalorieTarget = true;
      } catch (_) {}
    }

    final settingsRaw = await _db.getKV('user_settings');
    if (settingsRaw != null) {
      try {
        _settings = UserSettingsRecord.fromJson(
            jsonDecode(settingsRaw) as Map<String, dynamic>);
      } catch (_) {}
    }

    final favSplitsRaw = await _db.getKV('favorite_split_ids');
    if (favSplitsRaw != null) {
      try {
        final decoded = jsonDecode(favSplitsRaw) as List;
        _favoriteSplitIds = decoded.map((e) => (e as num).toInt()).toSet();
      } catch (_) {}
    }

    await _loadCheckIns();

    final blockedRaw = await _db.getKV('blocked_user_ids');
    if (blockedRaw != null) {
      try {
        final decoded = jsonDecode(blockedRaw) as List;
        _blockedUserIds = decoded
            .map((e) => e.toString())
            .where((id) => id.isNotEmpty)
            .toSet();
      } catch (_) {}
    } else {
      _blockedUserIds = {};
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
        PlanExerciseItem(
            name: 'Barbell Bench Press',
            sets: 4,
            reps: '6-8',
            weight: 60,
            muscle: 'Chest'),
        PlanExerciseItem(
            name: 'Overhead Press',
            sets: 3,
            reps: '8-10',
            weight: 40,
            muscle: 'Shoulders'),
        PlanExerciseItem(
            name: 'Incline Dumbbell Press',
            sets: 3,
            reps: '8-10',
            weight: 22.5,
            muscle: 'Chest'),
        PlanExerciseItem(
            name: 'Lateral Raises',
            sets: 3,
            reps: '12-15',
            weight: 10,
            muscle: 'Shoulders'),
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
        // Changes sent while the connection was down are not replayed.
        catchUpWithAccount();
        for (final roomInfo in _chatRooms) {
          _socket.joinRoom(roomInfo.id);
        }
        _socket.joinRoom(_activeChatRoom);
        final open = _openConversationRoom;
        if (open != null) unawaited(loadChatRoomMessages(open));
      }
      notifyListeners();
    };

    _socket.onOnlineCount = (count) {
      if (count == _onlineAthletes) return;
      _onlineAthletes = count;
      notifyListeners();
    };

    _socket.onChatMessage = (raw) async {
      final parsed = ChatMessageRecord.fromJson(raw).copyWith(
        pending: false,
        sendStatus: ChatSendStatus.sent,
        clearError: true,
      );
      final viewer = _currentUser?.id;
      if (!_canAccessChatRoom(parsed.room) ||
          parsed.message.isEmpty ||
          _blockedUserIds.contains(parsed.senderId) ||
          !parsed.createdAt.isAfter(DateTime.now().subtract(chatRetention))) {
        return;
      }
      await _db.upsertChatMessage(parsed);
      if (_currentUser?.id != viewer) return;
      final list =
          List<ChatMessageRecord>.from(_chatByRoom[parsed.room] ?? const []);
      final idx = list.indexWhere(
        (m) =>
            m.localId == parsed.localId ||
            (parsed.remoteId != null && m.remoteId == parsed.remoteId),
      );
      final wasNew = idx < 0;
      if (idx >= 0) {
        list[idx] = parsed;
      } else {
        list.add(parsed);
      }
      _chatByRoom[parsed.room] = list;
      _touchConversation(parsed);

      final isCurrentlyViewing = _openConversationRoom == parsed.room;
      final isFromOther = parsed.senderId != _currentUser?.id;
      if (isCurrentlyViewing) {
        await _markRoomRead(parsed.room);
      } else if (wasNew && isFromOther) {
        _chatUnreadByRoom[parsed.room] =
            (_chatUnreadByRoom[parsed.room] ?? 0) + 1;
        final channel = _chatRooms
            .where((r) => r.id == parsed.room)
            .map((r) => r.name)
            .firstOrNull;
        unawaited(FcmService.instance.showSocialNotification(
          title: parsed.room.startsWith('dm:')
              ? parsed.senderName
              : '${parsed.senderName} in #${channel ?? parsed.room}',
          body: _previewText(parsed.message, parsed.messageType),
          room: parsed.room,
          dedupKey: parsed.remoteId ?? parsed.localId,
        ));
      }
      notifyListeners();
    };

    _socket.onChatDeleted = (raw) async {
      final room = (raw['room'] ?? 'general').toString();
      final msgId = (raw['messageId'] ?? '').toString();
      await _db.deleteChatMessage(msgId);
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

    _socket.onCommunityPostCreated = (event) {
      unawaited(loadCommunityPosts());
      final post = event['post'];
      if (post is! Map) return;
      final author = post['user'];
      final authorId = author is Map ? '${author['_id'] ?? ''}' : '$author';
      if (authorId == _currentUser?.id || _blockedUserIds.contains(authorId)) {
        return;
      }
      final name =
          author is Map ? '${author['name'] ?? 'An athlete'}' : 'An athlete';
      final content = '${post['content'] ?? ''}'.trim();
      unawaited(FcmService.instance.showSocialNotification(
        title: '$name posted in Community',
        body: content.length > 140 ? '${content.substring(0, 139)}…' : content,
        room: 'feed',
        dedupKey: '${post['_id'] ?? content}',
      ));
    };
    _socket.onCommunityPostLiked = (_) => unawaited(loadCommunityPosts());
    _socket.onCommunityPostCommented = (_) => unawaited(loadCommunityPosts());
    _socket.onCommunityPostDeleted = (event) async {
      final id = event['postId'];
      if (id is! String || id.isEmpty) return;
      await _db.deleteCommunityPost(id);
      _communityPosts =
          _communityPosts.where((post) => post.remoteId != id).toList();
      notifyListeners();
    };
    _socket.onAchievementUnlocked = (_) => unawaited(loadAchievements());
    _socket.onStreakUpdated = (raw) {
      unawaited(_mergeCheckIns(raw).catchError((Object error) {
        debugPrint('Unable to apply live check-in: ${error.runtimeType}');
      }));
    };
    _socket.onDataSyncSignal = (event, payload) {
      if (event == 'userdata_updated') {
        _scheduleCloudPull();
        return;
      }
      if (event == 'cardio_updated' || payload['action'] == 'deleted') {
        unawaited(_applyLiveActivity(event, payload));
        return;
      }
      _socketSyncTimer?.cancel();
      _socketSyncTimer = Timer(const Duration(milliseconds: 250), () {
        if (_activeSync case final pending?) {
          unawaited(pending.whenComplete(refreshAndSyncAll));
        } else {
          unawaited(refreshAndSyncAll());
        }
      });
    };
  }

  Future<void> _applyLiveActivity(
      String event, Map<String, dynamic> payload) async {
    final owner = _currentUser?.id;
    try {
      switch (event) {
        case 'cardio_updated':
          if (payload['type'] != 'session_deleted') {
            await loadCardioSummary();
            return;
          }
          final session = _cardioSessions
              .where((item) => item.remoteId == payload['sessionId'])
              .firstOrNull;
          if (session == null) return;
          await _db.deleteCardioSession(session.localId);
          if (_currentUser?.id != owner) return;
          _cardioSessions = _cardioSessions
              .where((item) => item.localId != session.localId)
              .toList();
          break;
        case 'meal_updated':
          if (payload['action'] != 'deleted') {
            await refreshAndSyncAll();
            return;
          }
          final meal = _meals
              .where((item) => item.remoteId == payload['mealId'])
              .firstOrNull;
          if (meal == null) return;
          await _db.deleteMeal(meal.localId);
          if (_currentUser?.id != owner) return;
          _meals =
              _meals.where((item) => item.localId != meal.localId).toList();
          break;
        case 'plan_updated':
          final plan = _plans
              .where((item) => item.remoteId == payload['planId'])
              .firstOrNull;
          if (plan == null) return;
          await _db.deletePlan(plan.localId);
          if (_currentUser?.id != owner) return;
          _plans =
              _plans.where((item) => item.localId != plan.localId).toList();
          unawaited(refreshWorkoutWidget());
          break;
        case 'metric_updated':
          await refreshAndSyncAll();
          return;
        case 'workout_updated':
          final workout = _workouts
              .where((item) => item.remoteId == payload['workoutId'])
              .firstOrNull;
          if (workout == null) return;
          await _db.deleteWorkout(workout.localId);
          if (_currentUser?.id != owner) return;
          _workouts = _workouts
              .where((item) => item.localId != workout.localId)
              .toList();
          break;
      }
      _recomputeOfflineDerivedInsights();
      notifyListeners();
    } catch (error) {
      debugPrint('Live activity update failed: ${error.runtimeType}');
    }
  }

  Future<void> _persistCurrentUser() async {
    if (_currentUser == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_user', jsonEncode(_currentUser!.toJson()));
  }

  // ---- THEME ----
  Future<void> toggleTheme() async {
    _themeMode =
        _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'theme', _themeMode == ThemeMode.dark ? 'dark' : 'light');
  }

  // ---- AUTH ----
  Future<void> continueOffline({String name = 'Gym Athlete'}) async {
    await _unregisterFcmTokenBeforeAuthClear();
    _currentUser = UserProfile.offlineGuest(
        name: name.trim().isEmpty ? 'Gym Athlete' : name.trim());
    _token = null;
    _api.setToken(null);
    _socket.disconnect();
    _registeredDevicesCount = 0;
    _backendFcmConfigured = null;
    _pendingNotificationRoute = null;
    await _loadCustomExercises();
    _streakCheckInDates = {};
    await _loadCheckIns();
    unawaited(_resumeDailySteps());
    await _persistCurrentUser();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    _recomputeOfflineDerivedInsights();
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
    _api.setToken(token);
    _currentUser =
        await _keepOnboardingCompletion(UserProfile.fromJson(userMap));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
    await _loadCustomExercises();
    _streakCheckInDates = {};
    await _loadCheckIns();
    unawaited(_resumeDailySteps());
    await _persistCurrentUser();
    _socket.connect(token);
    notifyListeners();
    unawaited(refreshAndSyncAll());
    unawaited(_syncFcmForCurrentSession(requestPermissionIfNeeded: true));
  }

  Future<void> logout() async {
    await _fcm.updateRestAlert(null, owner: liveWorkout);
    liveWorkout.clear();
    if (_cardioRunning) await toggleCardioTimer();
    await _steps.stopRecording();
    _stepUploadTimer?.cancel();
    _stepUploadTimer = null;
    await _unregisterFcmTokenBeforeAuthClear();
    _socket.disconnect();
    _token = null;
    _currentUser = null;
    await refreshWorkoutWidget();
    _streakCheckInDates = {};
    _registeredDevicesCount = 0;
    _backendFcmConfigured = null;
    _pendingNotificationRoute = null;
    _api.setToken(null);
    await _loadCustomExercises();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('auth_user');
    notifyListeners();
  }

  // ---- PROFILE, ONBOARDING & SETTINGS ----
  Future<void> updateUserProfile(UserProfile updated) async {
    _currentUser = updated;
    await _persistCurrentUser();
    notifyListeners();

    final payload = {
      'name': updated.name,
      'email': updated.email,
      if (updated.profileImage != null) 'profileImage': updated.profileImage,
      'currentStreak': updated.currentStreak,
      'longestStreak': updated.longestStreak,
    };
    if (isCloudUser && _isOnline) {
      try {
        await _api.updateProfile(payload);
        await updateUserSettings(_settings);
      } catch (_) {
        await _db.enqueueSync('profile', updated.id, payload);
      }
    } else if (isCloudUser) {
      await _db.enqueueSync('profile', updated.id, payload);
    }
    _pendingSyncCount = await _db.getSyncQueueCount();
    notifyListeners();
  }

  Future<({bool syncedCloud, String imageValue})> updateProfilePhotoBytes(
    Uint8List pngBytes,
  ) async {
    final dataUri = 'data:image/png;base64,${base64Encode(pngBytes)}';
    final base = _currentUser ?? UserProfile.offlineGuest();
    _currentUser = base.copyWith(profileImage: dataUri);
    await _persistCurrentUser();
    notifyListeners();

    if (isCloudUser && _isOnline) {
      try {
        String finalUrl = dataUri;
        try {
          finalUrl = await _api.uploadImageToCloudinary(
            pngBytes,
            filename:
                'grindx_avatar_${DateTime.now().millisecondsSinceEpoch}.png',
          );
        } catch (_) {}
        await _api.updateProfilePicture(finalUrl);
        _currentUser = (_currentUser ?? base).copyWith(profileImage: finalUrl);
        await _persistCurrentUser();
        _pendingSyncCount = await _db.getSyncQueueCount();
        notifyListeners();
        return (syncedCloud: true, imageValue: finalUrl);
      } catch (_) {
        await _db
            .enqueueSync('profile_picture', base.id, {'profileImage': dataUri});
      }
    } else if (isCloudUser) {
      await _db
          .enqueueSync('profile_picture', base.id, {'profileImage': dataUri});
    }

    _pendingSyncCount = await _db.getSyncQueueCount();
    notifyListeners();
    return (syncedCloud: false, imageValue: dataUri);
  }

  Future<void> removeProfilePhoto() async {
    final base = _currentUser;
    if (base == null) return;
    _currentUser = base.copyWith(clearProfileImage: true);
    await _persistCurrentUser();
    notifyListeners();
    if (isCloudUser && _isOnline) {
      unawaited(_api.updateProfile({
        'name': base.name,
        'email': base.email,
        'profileImage': ''
      }).catchError((_) => <String, dynamic>{}));
    }
  }

  // Accounts that finished setup on this device. A profile refresh that
  // arrives before the server has recorded completion must not send the
  // user back into setup.
  static const _onboardedKey = 'onboarded_user_ids';

  Future<Set<String>> _onboardedIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_onboardedKey) ?? const []).toSet();
  }

  Future<void> _markOnboarded(String userId, bool done) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = (prefs.getStringList(_onboardedKey) ?? const []).toSet();
    if (done ? !ids.add(userId) : !ids.remove(userId)) return;
    await prefs.setStringList(_onboardedKey, ids.toList());
  }

  /// Keeps local completion when the server copy is behind, and re-sends
  /// the saved answers so the server catches up.
  Future<UserProfile> _keepOnboardingCompletion(UserProfile incoming) async {
    final existing = _currentUser;
    if (existing?.id == incoming.id &&
        await _db.hasPendingOnboarding(incoming.id)) {
      return existing!;
    }
    if (incoming.onboardingCompleted ||
        !(await _onboardedIds()).contains(incoming.id)) {
      return incoming;
    }
    final local = _currentUser?.id == incoming.id ? _currentUser! : incoming;
    if (isCloudUser &&
        (local.heightCm ?? 0) > 0 &&
        (local.currentWeightKg ?? 0) > 0 &&
        local.age != null) {
      unawaited(_api.submitOnboarding({
        'name': local.name,
        'goal': local.goal,
        'activityLevel': local.activityLevel,
        'experienceLevel': local.experienceLevel,
        'trainingFrequency': local.trainingFrequency,
        'fitnessGoals': {
          'goal': local.goal,
          'activityLevel': local.activityLevel,
          'experienceLevel': local.experienceLevel,
          'trainingFrequency': local.trainingFrequency,
        },
        'metrics': {
          'age': local.age,
          'gender': local.gender,
          'height': local.heightCm,
          'currentWeight': local.currentWeightKg,
          'targetWeight': local.targetWeightKg,
          'bodyFatPercentage': local.bodyFatPercentage,
        },
      }).then((_) {}, onError: (Object error) {
        debugPrint('Onboarding resend failed: $error');
      }));
    }
    return incoming.copyWith(onboardingCompleted: true);
  }

  Future<void> resetOnboardingSetup() async {
    if (_currentUser != null) {
      await _markOnboarded(_currentUser!.id, false);
      final owner = _currentUser!.id;
      if (isCloudUser) {
        await _db.enqueueSync('onboarding', 'onboarding-profile-$owner',
            {'ownerId': owner, 'reset': true});
        _pendingSyncCount = await _db.getSyncQueueCount();
      }
      if (_currentUser?.id != owner) return;
      _currentUser = _currentUser!.copyWith(onboardingCompleted: false);
      await _persistCurrentUser();
      notifyListeners();
    }
    if (isCloudUser && _isOnline) unawaited(refreshAndSyncAll());
  }

  @visibleForTesting
  void setSettingsForTest(UserSettingsRecord next) {
    _settings = next;
    notifyListeners();
  }

  Future<void> updateUserSettings(UserSettingsRecord next) async {
    final pushChanged = _settings.pushNotifications != next.pushNotifications;
    _settings = next;
    await _db.setKV('user_settings', jsonEncode(next.toJson()));
    unawaited(_cloudSave('settings', _settingsForCloud(next)));
    notifyListeners();

    if (isCloudUser && _isOnline) {
      final user = _currentUser;
      final body = {
        if (user != null)
          'profile': {
            'name': user.name,
            'email': user.email,
            'phone': user.phone,
            'location': user.location,
          },
        if (user != null)
          'fitnessGoals': {
            'goal': user.goal,
            'activityLevel': user.activityLevel,
            'targetWeight': user.targetWeightKg,
            'weeklyGoal': user.trainingFrequency,
            'trainingFrequency': user.trainingFrequency,
            'experienceLevel': user.experienceLevel,
          },
        'notifications': {
          'emailNotifications': next.emailNotifications,
          'pushNotifications': next.pushNotifications,
          'workoutReminders': next.workoutReminders,
          'mealReminders': next.mealReminders,
          'achievementAlerts': next.achievementAlerts,
        },
        'privacy': {'profileVisibility': next.profileVisibility},
        'preferences': {
          'theme': isDark ? 'dark' : 'light',
          'language': next.language,
          'units': next.units,
          'timeFormat': next.timeFormat,
        },
        'data': {
          'autoBackup': true,
          'syncAcrossDevices': next.autoSync,
        },
      };
      await _api.updateSettings(body).catchError((_) => <String, dynamic>{});
    }

    if (pushChanged) {
      if (next.pushNotifications) {
        unawaited(_syncFcmForCurrentSession(requestPermissionIfNeeded: true));
      } else {
        await _fcm.markPreferencesPaused();
        await _unregisterFcmTokenBeforeAuthClear(keepSignedInState: true);
      }
    }
  }

  /// Offline + Online TDEE/Macro computation using Mifflin-St Jeor (exact backend mirror)
  static ({
    int bmr,
    int tdee,
    NutritionTargets targets,
    String recommendedSplit
  }) calculateFitnessPlan({
    required double weightKg,
    required double heightCm,
    required int age,
    required String gender,
    required String activityLevel,
    required String goal,
    required int trainingFrequency,
  }) {
    final gOffset =
        gender == 'female' ? -161.0 : (gender == 'male' ? 5.0 : -78.0);
    final bmr = (10 * weightKg + 6.25 * heightCm - 5 * age + gOffset).round();
    const multMap = {
      'sedentary': 1.2,
      'light': 1.375,
      'moderate': 1.55,
      'very': 1.725,
      'extra': 1.9,
    };
    final tdee = (bmr * (multMap[activityLevel] ?? 1.55)).round();
    var targetCal = tdee.toDouble();
    if (goal == 'deficit') {
      targetCal = (tdee - 450).clamp(1300, 4800).toDouble();
    } else if (goal == 'bulk' || goal == 'strength') {
      targetCal = (tdee + 300).clamp(1500, 5200).toDouble();
    } else if (goal == 'recomposition') {
      targetCal = (tdee - 150).clamp(1400, 4800).toDouble();
    }
    final nutritionGoal = age < 18 ? 'maintenance' : goal;
    if (age < 18) targetCal = tdee.toDouble();
    final protein =
        (weightKg * (nutritionGoal == 'deficit' ? 2.1 : 1.9)).roundToDouble();
    final fat = ((targetCal * 0.27) / 9).roundToDouble();
    final carbs = ((targetCal - (protein * 4 + fat * 9)) / 4)
        .clamp(60, 700)
        .roundToDouble();

    final split = trainingFrequency >= 6
        ? 'Push / Pull / Legs (6-Day)'
        : trainingFrequency >= 4
            ? 'Upper / Lower Split (4-Day)'
            : 'Full Body Strength (3-Day)';

    return (
      bmr: bmr,
      tdee: tdee,
      targets: NutritionTargets(
        calories: targetCal,
        protein: protein,
        carbs: carbs,
        fat: fat,
        goalType: nutritionGoal,
      ),
      recommendedSplit: split,
    );
  }

  Future<void> completeOnboarding({
    required String goal,
    required String activityLevel,
    required String experienceLevel,
    required int trainingFrequency,
    required int age,
    required String gender,
    required double heightCm,
    required double currentWeightKg,
    double? targetWeightKg,
    double? bodyFatPercentage,
  }) async {
    final calc = calculateFitnessPlan(
      weightKg: currentWeightKg,
      heightCm: heightCm,
      age: age,
      gender: gender,
      activityLevel: activityLevel,
      goal: goal,
      trainingFrequency: trainingFrequency,
    );

    final owner = _currentUser?.id;
    if (_currentUser != null) {
      _currentUser = _currentUser!.copyWith(
        onboardingCompleted: true,
        goal: goal,
        activityLevel: activityLevel,
        experienceLevel: experienceLevel,
        trainingFrequency: trainingFrequency,
        age: age,
        gender: gender,
        heightCm: heightCm,
        currentWeightKg: currentWeightKg,
        targetWeightKg: targetWeightKg,
        bodyFatPercentage: bodyFatPercentage,
      );
      await _markOnboarded(_currentUser!.id, true);
      await _persistCurrentUser();
      // Let the shell see completion right away, before the slower saves.
      notifyListeners();
    }

    final onboardingPayload = {
      'goal': goal,
      'activityLevel': activityLevel,
      'experienceLevel': experienceLevel,
      'trainingFrequency': trainingFrequency,
      'fitnessGoals': {
        'goal': goal,
        'activityLevel': activityLevel,
        'experienceLevel': experienceLevel,
        'trainingFrequency': trainingFrequency,
        if (targetWeightKg != null) 'targetWeight': targetWeightKg,
      },
      'metrics': {
        'age': age,
        'gender': gender,
        'height': heightCm,
        'currentWeight': currentWeightKg,
        if (targetWeightKg != null) 'targetWeight': targetWeightKg,
        if (bodyFatPercentage != null) 'bodyFatPercentage': bodyFatPercentage,
      },
    };

    void requireOwner() {
      if (owner != _currentUser?.id) {
        throw StateError('Account changed while saving fitness setup.');
      }
    }

    requireOwner();
    if (isCloudUser) {
      await _db.enqueueSync('onboarding', 'onboarding-profile-$owner',
          {...onboardingPayload, 'ownerId': owner});
    }
    requireOwner();
    await updateNutritionTargets(calc.targets);
    requireOwner();
    final now = DateTime.now();
    await logBodyMetric(BodyMetricRecord(
      localId: 'onb-bm-${now.millisecondsSinceEpoch}',
      weight: currentWeightKg,
      bodyFatPercentage: bodyFatPercentage,
      notes: 'Fitness profile setup',
      date: now,
    ));
    requireOwner();
    if (isCloudUser && _isOnline) unawaited(refreshAndSyncAll());
    _pendingSyncCount = await _db.getSyncQueueCount();
    _recomputeOfflineDerivedInsights();
    unawaited(refreshWorkoutWidget());
    notifyListeners();
  }

  // ---- STREAK CHECK-IN ----
  String get _checkInStorageKey =>
      'training_check_ins_${_currentUser?.id ?? 'device'}';

  Future<void> _loadCheckIns() async {
    final storeKey = _checkInStorageKey;
    final raw = await _db.getKV(storeKey);
    if (storeKey == _checkInStorageKey) {
      _streakCheckInDates = {
        ..._streakCheckInDates,
        ..._parseCheckInDates(raw)
      };
    }
  }

  static Set<String> _parseCheckInDates(String? raw) {
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as List).whereType<String>().toSet();
    } catch (_) {
      return {};
    }
  }

  void _scheduleDayRollover() {
    _dayRolloverTimer?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    _dayRolloverTimer = Timer(next.difference(now), () {
      _scheduleDayRollover();
      _recomputeOfflineDerivedInsights();
      notifyListeners();
    });
  }

  bool get streakCheckedInToday =>
      _streakCheckInDates.contains(_dateKeyFor(DateTime.now()));

  Future<void> _mergeCheckIns(Map<String, dynamic> result) async {
    final keys = <String>{
      ..._streakCheckInDates,
      if (result['dateKey'] is String) result['dateKey'] as String,
      ...((result['checkInDates'] as List?) ?? const []).whereType<String>(),
    };
    if (keys.length == _streakCheckInDates.length) return;
    _streakCheckInDates = keys;
    final storageKey = _checkInStorageKey;
    _recomputeOfflineDerivedInsights();
    notifyListeners();
    await _db.setKV(storageKey, jsonEncode(keys.toList()));
  }

  Future<String> checkInStreakDaily() async {
    final now = DateTime.now();
    final today = _dateKeyFor(now);
    if (_savingCheckIn || _streakCheckInDates.contains(today)) {
      return 'Already checked in today.';
    }

    _savingCheckIn = true;
    final previous = _streakCheckInDates;
    final userId = _currentUser?.id;
    final payload = {
      'dateKey': today,
      'occurredAt': now.toUtc().toIso8601String(),
      'eventOffsetMinutes': now.timeZoneOffset.inMinutes,
    };
    final next = {...previous, today};
    _streakCheckInDates = next;
    int? queued;
    try {
      queued = await _db.saveStreakCheckIn(
        key: _checkInStorageKey,
        dates: jsonEncode(next.toList()),
        day: today,
        payload: isCloudUser ? payload : null,
      );
    } catch (_) {
      _streakCheckInDates = {..._streakCheckInDates}..remove(today);
      return 'Unable to save your check-in. Try again.';
    } finally {
      _savingCheckIn = false;
      _recomputeOfflineDerivedInsights();
      notifyListeners();
    }
    if (queued != null) {
      _pendingSyncCount = await _db.getSyncQueueCount();
      if (_isOnline) unawaited(_sendCheckIn(queued, payload, userId));
    }
    if (userId == _currentUser?.id) {
      unawaited(playWorkoutSound(WorkoutSound.streak));
    }
    return 'Day $currentStreakDays checked in!';
  }

  Future<void> _sendCheckIn(
      int queueId, Map<String, dynamic> payload, String? userId) async {
    try {
      final result = await _api.checkInStreak(payload);
      if (userId != _currentUser?.id) return;
      await _mergeCheckIns(result);
      await _db.removeSyncItem(queueId);
    } catch (error) {
      debugPrint('Check-in queued for retry: ${error.runtimeType}');
    } finally {
      _pendingSyncCount = await _db.getSyncQueueCount();
      if (userId == _currentUser?.id) notifyListeners();
    }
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

  int get currentStreakDays =>
      streakDaysOn(DateTime.now(), _streakCheckInDates);

  @visibleForTesting
  static int streakDaysOn(DateTime today, Set<String> keys) {
    var day = DateTime(today.year, today.month, today.day);
    if (!keys.contains(_dateKeyFor(day))) {
      day = DateTime(day.year, day.month, day.day - 1);
    }
    var streak = 0;
    while (keys.contains(_dateKeyFor(day))) {
      streak++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return streak;
  }

  int get longestStreakDays {
    final dates = _streakCheckInDates.toList()..sort();
    var longest = 0;
    var run = 0;
    DateTime? previous;
    for (final key in dates) {
      final day = DateTime.tryParse('${key}T00:00:00Z');
      if (day == null) continue;
      run = previous != null && day.difference(previous).inDays == 1
          ? run + 1
          : 1;
      if (run > longest) longest = run;
      previous = day;
    }
    return longest;
  }

  double get totalVolumeAllTime =>
      _workouts.fold(0.0, (s, w) => s + w.totalVolume);

  Map<String, double> nutritionTotalsForDate(DateTime date) {
    double cal = 0, pro = 0, carb = 0, fat = 0;
    for (final m in _meals) {
      final local = m.consumedAt.toLocal();
      if (local.year == date.year &&
          local.month == date.month &&
          local.day == date.day) {
        cal += m.calories;
        pro += m.protein;
        carb += m.carbs;
        fat += m.fat;
      }
    }
    return {'calories': cal, 'protein': pro, 'carbs': carb, 'fat': fat};
  }

  Map<String, double> get todayNutritionTotals =>
      nutritionTotalsForDate(DateTime.now());

  List<MealLogRecord> mealsForDate(DateTime date) => _meals.where((m) {
        final local = m.consumedAt.toLocal();
        return local.year == date.year &&
            local.month == date.month &&
            local.day == date.day;
      }).toList();

  /// Returns latest logged weight/reps summary for an exercise directly from local SQLite history.
  String? previousPerformanceHint(String exerciseName) {
    final target = exerciseName.trim().toLowerCase();
    for (final w in _workouts) {
      for (final ex in w.exercises) {
        if (ex.exerciseName.trim().toLowerCase() == target &&
            ex.sets.isNotEmpty) {
          final best = ex.sets.reduce(
              (a, b) => (a.weight * a.reps) >= (b.weight * b.reps) ? a : b);
          final wStr = best.weight == best.weight.roundToDouble()
              ? best.weight.round().toString()
              : best.weight.toStringAsFixed(1);
          return 'Last: ${wStr}kg x ${best.reps} (${ex.sets.length} sets)';
        }
      }
    }
    final pr = _personalRecords[exerciseName];
    if (pr != null) {
      final wStr = pr.maxWeight == pr.maxWeight.roundToDouble()
          ? pr.maxWeight.round().toString()
          : pr.maxWeight.toStringAsFixed(1);
      return 'PR: ${wStr}kg x ${pr.maxReps}';
    }
    return null;
  }

  List<({DateTime date, double bestWeight, double volume, int reps})>
      exerciseHistoryFor(
    String exerciseName,
  ) {
    final target = exerciseName.trim().toLowerCase();
    final pts =
        <({DateTime date, double bestWeight, double volume, int reps})>[];
    for (final w in _workouts.reversed) {
      for (final ex in w.exercises) {
        if (ex.exerciseName.trim().toLowerCase() == target &&
            ex.sets.isNotEmpty) {
          double bestW = 0;
          int bestR = 0;
          double vol = 0;
          for (final s in ex.sets) {
            vol += s.weight * s.reps;
            if (s.weight > bestW || (s.weight == bestW && s.reps > bestR)) {
              bestW = s.weight;
              bestR = s.reps;
            }
          }
          pts.add((
            date: w.completedAt,
            bestWeight: bestW,
            volume: vol,
            reps: bestR
          ));
        }
      }
    }
    return pts;
  }

  Set<WorkoutTip> _seenWorkoutTips = {};
  bool hasSeenWorkoutTip(WorkoutTip tip) => _seenWorkoutTips.contains(tip);

  Future<void> dismissWorkoutTip(WorkoutTip tip) async {
    if (!_seenWorkoutTips.add(tip)) return;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        'workout_seen_tips', _seenWorkoutTips.map((tip) => tip.name).toList());
  }

  Future<void> replayWorkoutTips() async {
    _seenWorkoutTips.clear();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('workout_seen_tips');
  }

  bool _ghostLifter = true;
  bool get ghostLifter => _ghostLifter;
  Future<void> setGhostLifter(bool enabled) async {
    _ghostLifter = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('workout_ghost_lifter', enabled);
  }

  RestCue _restCue = RestCue.tone;
  RestCue get restCue => _restCue;
  Future<void> setRestCue(RestCue cue) async {
    _restCue = cue;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('workout_rest_cue', cue.name);
    final deadline = liveWorkout.value?.restDeadline;
    if (deadline != null && deadline.isAfter(DateTime.now())) {
      await _fcm.updateRestAlert(deadline, owner: liveWorkout, cue: cue);
    }
  }

  late final liveWorkout = LiveWorkout()..addListener(_publishLiveWorkout);
  Future<void> _livePlatformWrites = Future.value();

  void _publishLiveWorkout() {
    final workout = liveWorkout.value;
    _livePlatformWrites =
        _livePlatformWrites.then((_) => WorkoutPlatform.publish(workout));
  }

  Future<void> _strengthDraftWrites = Future.value();

  String get _strengthDraftKey =>
      'strength_draft_${_currentUser?.id ?? 'device'}';

  Future<Map<String, dynamic>?> loadStrengthDraft() async {
    if (liveWorkout.hasDraftCache) return liveWorkout.draft;
    if (!initialized) return null;
    final owner = _currentUser?.id;
    await _strengthDraftWrites;
    if (owner != _currentUser?.id) return null;
    if (liveWorkout.hasDraftCache) return liveWorkout.draft;
    final raw = await _db.getKV(_strengthDraftKey);
    if (raw == null) return null;
    final json = jsonDecode(raw);
    return json is Map ? Map<String, dynamic>.from(json) : null;
  }

  Future<void> saveStrengthDraft(String? ownerId, Map<String, dynamic>? draft) {
    if (ownerId != _currentUser?.id) return Future.value();
    liveWorkout.draft = draft;
    liveWorkout.hasDraftCache = true;
    if (!initialized) return Future.value();
    final key = _strengthDraftKey;
    return _strengthDraftWrites = _strengthDraftWrites.then((_) async {
      await _db.setKV(key, jsonEncode(draft));
    }).catchError((Object error) {
      debugPrint('Could not save strength draft: ${error.runtimeType}');
    });
  }

  String get _capsuleOwner => _currentUser?.id ?? 'device';

  Future<List<PrCapsule>> prCapsules() => _db.prCapsules(_capsuleOwner);

  bool get _protectCapsuleAudio =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  Future<void> addPrCapsule(PrCapsule capsule, Uint8List audio) async {
    final owner = _capsuleOwner;
    final stored = _protectCapsuleAudio
        ? await WorkoutPlatform.invoke<Uint8List>('protectCapsuleAudio', audio)
        : audio;
    if (stored == null || owner != _capsuleOwner) {
      throw StateError('Could not protect the voice note');
    }
    await _db.addPrCapsule(owner, capsule, stored);
  }

  Future<bool> revealPrCapsule(String id) =>
      _db.revealPrCapsule(_capsuleOwner, id);

  Future<Uint8List?> prCapsuleAudio(String id) async {
    final owner = _capsuleOwner;
    final stored = await _db.prCapsuleAudio(owner, id);
    if (stored == null || owner != _capsuleOwner) return null;
    return _protectCapsuleAudio
        ? WorkoutPlatform.invoke<Uint8List>('readCapsuleAudio', stored)
        : stored;
  }

  Future<void> deletePrCapsule(String id) =>
      _db.deletePrCapsule(_capsuleOwner, id);

  // ---- WORKOUT LOGGING, UPDATING, DELETING ----
  Future<List<PrCapsule>> logWorkout(WorkoutSessionRecord workout) async {
    final owner = _capsuleOwner;
    final session = workout.copyWith(ownerId: owner);
    final unlocked = await _db.saveWorkoutAndUnlockCapsules(owner, session);
    _workouts = [
      session,
      ..._workouts.where((item) => item.localId != session.localId)
    ];
    for (final ex in session.exercises) {
      for (final s in ex.sets) {
        if (!s.completed || s.weight <= 0 || s.setType == 'warmup') continue;
        final existing = _personalRecords[ex.exerciseName];
        if (existing == null ||
            s.weight > existing.maxWeight ||
            (s.weight == existing.maxWeight && s.reps > existing.maxReps)) {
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

    if (owner != _capsuleOwner) return const [];
    final queued = {...session.toApiPayload(), 'ownerId': owner};
    if (isCloudUser && _isOnline) {
      try {
        final res = await _api.createWorkout(session.toApiPayload());
        final remote = WorkoutSessionRecord.fromJson(
            Map<String, dynamic>.from((res['workout'] as Map?) ?? {}));
        await _db.upsertWorkout(session.copyWith(
          remoteId: remote.remoteId,
          synced: true,
        ));
        _workouts = await _db.getWorkouts();
      } catch (_) {
        await _db.enqueueSync('workout', session.localId, queued);
      }
    } else if (isCloudUser) {
      await _db.enqueueSync('workout', session.localId, queued);
    }

    _pendingSyncCount = await _db.getSyncQueueCount();
    _recomputeOfflineDerivedInsights();
    notifyListeners();
    return owner == _capsuleOwner ? unlocked : const [];
  }

  Future<void> updateWorkoutSession(WorkoutSessionRecord updated) async {
    final cloud = isCloudUser && updated.remoteId != null;
    final owner = _currentUser?.id;
    // Marked as not sent until the server has it, so a refresh never puts the
    // old version back over this edit.
    await _db.upsertWorkout(cloud ? updated.copyWith(synced: false) : updated);
    _workouts = await _db.getWorkouts();
    if (cloud) {
      var sent = false;
      if (_isOnline) {
        try {
          await _api.updateWorkout(updated.remoteId!, updated.toApiPayload());
          sent = true;
        } catch (_) {}
      }
      if (sent) {
        await _db.upsertWorkout(updated.copyWith(synced: true));
      } else {
        await _db.enqueueSync('workout_update', updated.localId, {
          ...updated.toApiPayload(),
          'remoteId': updated.remoteId,
          'ownerId': owner,
        });
        _pendingSyncCount = await _db.getSyncQueueCount();
      }
      _workouts = await _db.getWorkouts();
    }
    _recomputeOfflineDerivedInsights();
    notifyListeners();
  }

  Future<void> toggleWorkoutVisibility(WorkoutSessionRecord w) async {
    final next = !w.isPublic;
    await _db.upsertWorkout(w.copyWith(isPublic: next));
    _workouts = await _db.getWorkouts();
    notifyListeners();
    if (isCloudUser && _isOnline && w.remoteId != null) {
      unawaited(
          _api.toggleWorkoutVisibility(w.remoteId!).catchError((_) => next));
    }
  }

  /// How long Undo stays available after a delete. The account only hears
  /// about the delete once this has passed.
  static const undoWindow = Duration(seconds: 5);

  Map<String, dynamic> _afterUndoWindow(Map<String, dynamic> payload) => {
        ...payload,
        'notBefore': DateTime.now().add(undoWindow).toUtc().toIso8601String(),
      };

  static bool _waitingForUndo(Map payload) {
    final notBefore = DateTime.tryParse('${payload['notBefore'] ?? ''}');
    return notBefore != null && notBefore.isAfter(DateTime.now());
  }

  /// Sends deletes whose undo window has closed. They are stored first, so
  /// one made just before the app closes is still sent on the next sync.
  void _sendAfterUndoWindow() {
    final owner = _currentUser?.id;
    unawaited(Future<void>.delayed(
        undoWindow + const Duration(milliseconds: 300), () async {
      if (_currentUser?.id != owner || !isCloudUser || !_isOnline) return;
      await _activeSync;
      if (_currentUser?.id == owner) await refreshAndSyncAll();
    }).catchError((Object error) {
      debugPrint(
          'Deferred delete waits for the next sync: ${error.runtimeType}');
    }));
  }

  /// True when the item can come back: it was not sent to the account yet.
  Future<bool> _cancelDeferredDelete(
      String type, String localId, bool queued) async {
    final result = await _db.cancelDeferredDelete(type, localId);
    if (result < 0) return false;
    return !queued || result == 1;
  }

  Future<void> deleteWorkoutSession(WorkoutSessionRecord w) async {
    await _db.deleteWorkout(w.localId);
    _workouts = await _db.getWorkouts();
    if (isCloudUser && w.remoteId != null) {
      await _db.enqueueSync(
          'workout_delete',
          w.localId,
          _afterUndoWindow(
              {'remoteId': w.remoteId, 'ownerId': _currentUser?.id}));
      _pendingSyncCount = await _db.getSyncQueueCount();
      _sendAfterUndoWindow();
    }
    _recomputeOfflineDerivedInsights();
    notifyListeners();
  }

  /// Puts a deleted workout back, exactly as it was, inside [undoWindow].
  Future<bool> undoDeleteWorkoutSession(WorkoutSessionRecord w) async {
    if (!await _cancelDeferredDelete(
        'workout_delete', w.localId, isCloudUser && w.remoteId != null)) {
      return false;
    }
    await _db.upsertWorkout(w);
    _workouts = await _db.getWorkouts();
    _pendingSyncCount = await _db.getSyncQueueCount();
    _recomputeOfflineDerivedInsights();
    notifyListeners();
    return true;
  }

  Future<void> quickLogExerciseSet(
      ExerciseItem exercise, double weight, int reps) async {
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
          sets: [
            ExerciseSetLog(
                reps: reps,
                weight: weight,
                restSeconds: _settings.defaultRestSeconds)
          ],
        ),
      ],
    );
    final owner = currentUser?.id;
    final prior = personalRecords[exercise.name];
    await logWorkout(session);
    final record = personalRecords[exercise.name];
    final newRecord = record != null &&
        (prior == null ||
            record.maxWeight > prior.maxWeight ||
            (record.maxWeight == prior.maxWeight &&
                record.maxReps > prior.maxReps));
    unawaited(newRecord ? GrindHaptics.heavy() : GrindHaptics.light());
    if (owner == currentUser?.id) {
      unawaited(
          playWorkoutSound(newRecord ? WorkoutSound.record : WorkoutSound.set));
    }
  }

  // ---- PLANS & CUSTOM SPLITS ----
  String get _planCalendarKey =>
      'plan_calendar_${_currentUser?.id ?? 'device'}';

  Future<Map<int, Set<String>>> loadPlanCalendar() async {
    final raw = await _db.getKV(_planCalendarKey);
    if (raw == null) return {};
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return {};
      return {
        for (int day = 1; day <= 7; day++)
          day: (map['$day'] is List ? map['$day'] as List : const [])
              .whereType<String>()
              .toSet(),
      };
    } on FormatException {
      return {};
    }
  }

  WorkoutPlanRecord? _scheduledWorkout(Set<String> ids) => _plans
      .where((plan) =>
          plan.exercises.isNotEmpty &&
          (ids.contains(plan.localId) ||
              (plan.remoteId != null && ids.contains(plan.remoteId))))
      .firstOrNull;

  Future<WorkoutPlanRecord?> workoutPlanForDay(int weekday) async {
    final schedule = await loadPlanCalendar();
    return _scheduledWorkout(schedule[weekday] ?? const {});
  }

  int planCalendarRevision = 0;

  Future<WorkoutStart> workoutStartFor(DateTime date) async {
    final owner = currentUser?.id;
    final draft = await loadStrengthDraft();
    if (owner != currentUser?.id) return const WorkoutStart();
    final start = resolveWorkoutStart(draft: draft);
    if (start.kind == WorkoutStartKind.resume || !initialized) return start;
    final local = date.toLocal();
    final now = DateTime.now();
    final plan = WorkoutStart.sameDay(local, now)
        ? await workoutPlanForDay(local.weekday)
        : _scheduledWorkout(
            (await loadPlanCalendar())[local.weekday] ?? const {});
    if (owner != currentUser?.id) return const WorkoutStart();
    return resolveWorkoutStart(plan: plan, draft: draft);
  }

  WorkoutStart resolveWorkoutStart({
    WorkoutPlanRecord? plan,
    Map<String, dynamic>? draft,
  }) {
    final snapshot = liveWorkout.value;
    final savedDraft = liveWorkout.hasDraftCache ? liveWorkout.draft : draft;
    final draftId = savedDraft?['localId'];
    final recoverable = savedDraft != null &&
        (savedDraft['exercises'] as List?)?.isNotEmpty == true &&
        !workouts.any((workout) => workout.localId == draftId);
    if (snapshot != null || recoverable) {
      final name = (savedDraft?['title'] as String?)?.trim();
      return WorkoutStart(
          draftTitle:
              name == null || name.isEmpty ? 'Workout in progress' : name);
    }
    if (plan != null && plan.exercises.isNotEmpty) {
      return WorkoutStart(plan: plan);
    }
    return WorkoutStart(
        previous: workouts.where((w) => w.exercises.isNotEmpty).firstOrNull);
  }

  int _workoutWidgetRevision = 0;

  Future<void> refreshWorkoutWidget() async {
    if (!WorkoutPlatform.supported) return;
    final revision = ++_workoutWidgetRevision;
    if (!_initialized || !isLoggedIn) {
      await WorkoutPlatform.invoke<void>('workoutWidget', <String, String>{});
      return;
    }
    try {
      final schedule = await loadPlanCalendar();
      if (revision != _workoutWidgetRevision) return;
      final plans = <String, String>{};
      for (final item in schedule.entries) {
        final plan = _scheduledWorkout(item.value);
        if (plan != null) plans['${item.key}'] = plan.name;
      }
      await WorkoutPlatform.invoke<void>('workoutWidget', plans);
    } catch (error) {
      debugPrint('Workout widget schedule unavailable: ${error.runtimeType}');
    }
  }

  Future<void> savePlanCalendar(Map<int, Set<String>> schedule) async {
    await _db.setKV(
        _planCalendarKey,
        jsonEncode({
          for (final entry in schedule.entries)
            '${entry.key}': entry.value.toList(),
        }));
    unawaited(_cloudSave('plan_calendar', {
      for (final entry in schedule.entries)
        '${entry.key}': entry.value.toList(),
    }));
    planCalendarRevision++;
    notifyListeners();
    await refreshWorkoutWidget();
  }

  Future<void> savePlan(WorkoutPlanRecord plan) async {
    final isEdit = plan.remoteId != null && plan.remoteId!.isNotEmpty;
    await _db.upsertPlan(plan);
    unawaited(GrindHaptics.light());
    _plans = await _db.getPlans();

    if (isCloudUser && _isOnline) {
      try {
        final res = isEdit
            ? await _api.updatePlan(plan.remoteId!, plan.toApiPayload())
            : await _api.createPlan(plan.toApiPayload());
        final remote = WorkoutPlanRecord.fromJson(
            Map<String, dynamic>.from((res['plan'] as Map?) ?? {}));
        await _db.upsertPlan(plan.copyWith(
            remoteId: remote.remoteId ?? plan.remoteId, synced: true));
        _plans = await _db.getPlans();
      } catch (_) {
        await _db.enqueueSync(isEdit ? 'plan_update' : 'plan', plan.localId, {
          ...plan.toApiPayload(),
          if (plan.remoteId != null) '_id': plan.remoteId,
        });
      }
    } else if (isCloudUser) {
      await _db.enqueueSync(isEdit ? 'plan_update' : 'plan', plan.localId, {
        ...plan.toApiPayload(),
        if (plan.remoteId != null) '_id': plan.remoteId,
      });
    }

    _pendingSyncCount = await _db.getSyncQueueCount();
    unawaited(refreshWorkoutWidget());
    notifyListeners();
  }

  Future<void> duplicatePlan(WorkoutPlanRecord plan) async {
    final copy = WorkoutPlanRecord(
      localId: 'plan-copy-${DateTime.now().millisecondsSinceEpoch}',
      name: '${plan.name} (Copy)',
      description: plan.description,
      category: plan.category,
      exercises: plan.exercises,
      updatedAt: DateTime.now(),
    );
    await savePlan(copy);
  }

  Future<void> deletePlan(WorkoutPlanRecord plan) async {
    await _db.deletePlan(plan.localId);
    _plans = await _db.getPlans();
    if (isCloudUser && plan.remoteId != null) {
      unawaited(_deleteRemote('plan_delete', plan.localId, plan.remoteId!,
          () => _api.deletePlan(plan.remoteId!)));
    }
    unawaited(refreshWorkoutWidget());
    notifyListeners();
  }

  Future<void> addExerciseToExistingPlan(
      WorkoutPlanRecord plan, ExerciseItem ex) async {
    final alreadyExists = plan.exercises
        .any((e) => e.name.toLowerCase() == ex.name.toLowerCase());
    if (alreadyExists) return;
    final nextExercises = [
      ...plan.exercises,
      PlanExerciseItem(
        name: ex.name,
        sets: 3,
        reps: '8-12',
        weight: _personalRecords[ex.name]?.maxWeight ?? 0,
        rest: _settings.defaultRestSeconds,
        muscle: ex.muscleGroup,
      ),
    ];
    await savePlan(plan.copyWith(
        exercises: nextExercises, updatedAt: DateTime.now(), synced: false));
  }

  Future<void> saveCustomSplit(CustomSplitRecord split) async {
    await _db.upsertCustomSplit(split);
    unawaited(GrindHaptics.light());
    unawaited(
        _cloudSave('custom_split:${_cloudId(split.localId)}', split.toJson()));
    _customSplits = await _db.getCustomSplits();
    notifyListeners();
  }

  Future<void> deleteCustomSplit(CustomSplitRecord split) async {
    await _db.deleteCustomSplit(split.localId);
    unawaited(_cloudSave('custom_split:${_cloudId(split.localId)}', null,
        deleted: true));
    _customSplits = await _db.getCustomSplits();
    notifyListeners();
  }

  Future<void> toggleFavoriteSplit(int splitId) async {
    final next = !_favoriteSplitIds.contains(splitId);
    if (next) {
      _favoriteSplitIds.add(splitId);
    } else {
      _favoriteSplitIds.remove(splitId);
    }
    await _db.setKV(
        'favorite_split_ids', jsonEncode(_favoriteSplitIds.toList()));
    notifyListeners();
    if (isCloudUser && _isOnline) {
      unawaited(_api.toggleFavoriteSplit(splitId, next).catchError((_) {}));
    }
  }

  Future<WorkoutPlanRecord> cloneLegendWorkoutToPlan(
      LegendProfile legend) async {
    final plan = WorkoutPlanRecord(
      localId: 'legend-${legend.id}-${DateTime.now().millisecondsSinceEpoch}',
      name: '${legend.name} Signature Split',
      description:
          '${legend.titleTag} (${legend.achievement}) — ${legend.quote}',
      category: 'Hypertrophy',
      updatedAt: DateTime.now(),
      exercises: legend.sampleWorkout
          .map((e) => PlanExerciseItem(
                name: e.name,
                sets: e.sets,
                reps: e.reps,
                rest: 90,
                muscle: e.muscle,
              ))
          .toList(),
    );
    await savePlan(plan);
    return plan;
  }

  // ---- MEALS, TEMPLATES & HYDRATION ----
  Future<void> _mealLogWrites = Future.value();

  Future<void> logMeal(MealLogRecord meal) async {
    final owner = _currentUser?.id;
    final write = _mealLogWrites.then((_) async {
      if (owner != _currentUser?.id) return;
      final now = DateTime.now();
      final today = _dateKeyFor(now);
      final target = nutritionTargets.calories;
      final before = nutritionTotalsForDate(now)['calories'] ?? 0;
      await _db.upsertMeal(meal, queueForSync: isCloudUser);
      await _reloadMealsAfterEdit();
      if (owner != _currentUser?.id) return;
      final after = nutritionTotalsForDate(now)['calories'] ?? 0;
      final key = 'nutrition_feedback_${owner ?? 'device'}';
      final reached = _dateKeyFor(meal.consumedAt.toLocal()) == today &&
          target > 0 &&
          before < target &&
          after >= target &&
          await _db.getKV(key) != today;
      if (reached) {
        await _db.setKV(key, today);
        unawaited(GrindHaptics.heavy());
      } else {
        unawaited(GrindHaptics.light());
      }
    });
    _mealLogWrites =
        write.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    await write;
    if (owner != _currentUser?.id) return;
    if (isCloudUser && _isOnline) {
      final owner = _currentUser?.id;
      await _activeSync;
      if (_currentUser?.id == owner) await refreshAndSyncAll();
    }
  }

  Future<void> _reloadMealsAfterEdit() async {
    _meals = await _db.getMeals();
    _pendingSyncCount = await _db.getSyncQueueCount();
    _recomputeOfflineDerivedInsights();
    notifyListeners();
  }

  static const mealUndoDuration = Duration(seconds: 6);

  Future<void> deleteMeal(MealLogRecord meal) async {
    final owner = _currentUser?.id;
    await _db.queueMealDeletion(
        meal.localId, DateTime.now().add(mealUndoDuration));
    await _reloadMealsAfterEdit();
    unawaited(Future<void>.delayed(mealUndoDuration, () async {
      if (_currentUser?.id != owner) return;
      if (isCloudUser) {
        await _activeSync;
        if (_currentUser?.id == owner) await refreshAndSyncAll();
      } else {
        final queue = await _db.getSyncQueue();
        for (final item in queue) {
          if (item['entity_type'] != 'meal_delete' ||
              item['local_id'] != meal.localId) {
            continue;
          }
          final payload = jsonDecode(item['payload_json'] as String) as Map;
          if (DateTime.parse(payload['undoUntil'] as String)
              .isAfter(DateTime.now())) {
            continue;
          }
          await _db.completeMealDeletion(meal.localId);
          if (_currentUser?.id == owner) await _reloadMealsAfterEdit();
        }
      }
    }).catchError((Object error) {
      debugPrint('Meal deletion deferred: ${error.runtimeType}');
    }));
  }

  Future<bool> undoDeleteMeal(String localId) async {
    final undone = await _db.undoMealDeletion(localId);
    if (undone) await _reloadMealsAfterEdit();
    return undone;
  }

  Future<void> saveMealTemplate(MealTemplateRecord template) async {
    await _db.upsertMealTemplate(template);
    unawaited(GrindHaptics.light());
    unawaited(_cloudSave(
        'meal_template:${_cloudId(template.localId)}', template.toJson()));
    _mealTemplates = await _db.getMealTemplates();
    notifyListeners();
  }

  Future<void> deleteMealTemplate(MealTemplateRecord template) async {
    await _db.deleteMealTemplate(template.localId);
    await _cloudSave('meal_template:${_cloudId(template.localId)}', null,
        deleted: true, deferred: true);
    _mealTemplates = await _db.getMealTemplates();
    notifyListeners();
  }

  Future<bool> undoDeleteMealTemplate(MealTemplateRecord template) async {
    if (!await _cancelDeferredDelete('user_data',
        'meal_template:${_cloudId(template.localId)}', isCloudUser)) {
      return false;
    }
    await _db.upsertMealTemplate(template);
    _mealTemplates = await _db.getMealTemplates();
    _pendingSyncCount = await _db.getSyncQueueCount();
    notifyListeners();
    return true;
  }

  Future<void> addWaterMl(int deltaMl) =>
      _setWaterMl((_todayHydration.amountMl + deltaMl).clamp(0, 12000));

  /// Sets today's water to exactly [cups] 250 ml cups (tapping cups).
  Future<void> setWaterCups(int cups) =>
      _setWaterMl((cups * 250).clamp(0, 12000));

  Future<void> _setWaterMl(int amountMl) async {
    final key = _dateKeyFor(DateTime.now());
    final addedWater = amountMl > _todayHydration.amountMl;
    _todayHydration = HydrationRecord(
      dateKey: key,
      amountMl: amountMl,
      targetMl: _todayHydration.targetMl,
    );
    notifyListeners();
    await _db.upsertHydration(_todayHydration);
    unawaited(_cloudSave('hydration:$key', {
      'amountMl': _todayHydration.amountMl,
      'targetMl': _todayHydration.targetMl,
    }));
    if (addedWater) unawaited(GrindHaptics.light());
    unawaited(syncHydrationReminders());
  }

  // ---- HYDRATION REMINDERS ----
  bool _hydrationReminders = true;
  String? _hydrationScheduleKey;
  bool get hydrationRemindersEnabled => _hydrationReminders;

  Future<void> setHydrationReminders(bool enabled) async {
    _hydrationReminders = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hydration_reminders', enabled);
    unawaited(_cloudSave('hydration_reminders', enabled));
    await syncHydrationReminders(force: true, askPermission: enabled);
  }

  /// Reschedules the two-hourly water reminders when the day, goal state or
  /// target changes. Cheap to call often.
  Future<void> syncHydrationReminders(
      {bool force = false, bool askPermission = false}) async {
    if (!_initialized || !isLoggedIn) return;
    final today = _dateKeyFor(DateTime.now());
    final hydration = _todayHydration.dateKey == today
        ? _todayHydration
        : HydrationRecord(dateKey: today, targetMl: _todayHydration.targetMl);
    final goalMet =
        hydration.targetMl > 0 && hydration.amountMl >= hydration.targetMl;
    final key = '$today|$goalMet|${hydration.targetMl}|$_hydrationReminders';
    if (!force && key == _hydrationScheduleKey) return;
    _hydrationScheduleKey = key;
    try {
      final prefs = await SharedPreferences.getInstance();
      final ask = askPermission ||
          (_hydrationReminders && !(prefs.getBool('hydration_asked') ?? false));
      if (ask) await prefs.setBool('hydration_asked', true);
      await _fcm.applyHydrationReminders(
        enabled: _hydrationReminders,
        goalMetToday: goalMet,
        targetMl: hydration.targetMl,
        requestPermission: ask,
      );
    } catch (error) {
      _hydrationScheduleKey = null;
      debugPrint('Hydration reminders unavailable: $error');
    }
  }

  Future<void> setHydrationTargetMl(int targetMl) async {
    final key = _dateKeyFor(DateTime.now());
    _todayHydration = HydrationRecord(
      dateKey: key,
      amountMl: _todayHydration.amountMl,
      targetMl: targetMl.clamp(1000, 8000),
    );
    await _db.upsertHydration(_todayHydration);
    unawaited(_cloudSave('hydration:$key', {
      'amountMl': _todayHydration.amountMl,
      'targetMl': _todayHydration.targetMl,
    }));
    notifyListeners();
    unawaited(syncHydrationReminders());
  }

  Future<void> resetTodayHydration() => _setWaterMl(0);

  Future<void> updateNutritionTargets(NutritionTargets targets) async {
    _nutritionTargets = targets;
    _hasSavedCalorieTarget = true;
    await _db.setKV('nutrition_targets', jsonEncode(targets.toJson()));
    notifyListeners();
    if (isCloudUser && _isOnline) {
      unawaited(
          _api.updateNutritionTargets(targets.toJson()).catchError((_) {}));
    }
  }

  Future<void> logBodyMetric(BodyMetricRecord metric) async {
    final owner = currentUser?.id;
    await _db.upsertBodyMetric(metric);
    if (owner != currentUser?.id) return;
    final queued = {...metric.toApiPayload(), 'ownerId': owner};
    unawaited(GrindHaptics.light());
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
        await _db.enqueueSync('body_metric', metric.localId, queued);
      }
    } else if (isCloudUser) {
      await _db.enqueueSync('body_metric', metric.localId, queued);
    }

    _pendingSyncCount = await _db.getSyncQueueCount();
    _recomputeOfflineDerivedInsights();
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
    unawaited(_cloudSave('favorite_exercises', (_favorites.toList()..sort())));
  }

  // ---- EXERCISE REVIEWS (OFFLINE + ONLINE) ----
  Future<void> loadExerciseReviews(String exerciseId) async {
    _reviewsByExercise[exerciseId] = await _db.getReviews(exerciseId);
    notifyListeners();
    if (!_isOnline) return;
    try {
      final list = await _api.fetchReviews(exerciseId);
      for (final raw in list) {
        final rev = ExerciseReviewRecord.fromJson(
            Map<String, dynamic>.from(raw as Map));
        await _db.upsertReview(rev);
      }
      _reviewsByExercise[exerciseId] = await _db.getReviews(exerciseId);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> submitExerciseReview(
      String exerciseId, int rating, String comment) async {
    final author = _currentUser?.name ?? 'Gym Athlete';
    final local = ExerciseReviewRecord(
      localId: 'rev-${DateTime.now().millisecondsSinceEpoch}',
      exerciseId: exerciseId,
      author: author,
      rating: rating.clamp(1, 5),
      comment: comment.trim(),
      createdAt: DateTime.now(),
      pending: !isCloudUser || !_isOnline,
    );
    await _db.upsertReview(local);
    _reviewsByExercise[exerciseId] = await _db.getReviews(exerciseId);
    notifyListeners();

    if (isCloudUser && _isOnline) {
      try {
        await _api.createReview(exerciseId, rating, comment.trim());
        await loadExerciseReviews(exerciseId);
      } catch (_) {
        await _db.enqueueSync('review', local.localId, {
          'exerciseId': exerciseId,
          'rating': rating,
          'comment': comment.trim(),
        });
      }
    } else if (isCloudUser) {
      await _db.enqueueSync('review', local.localId, {
        'exerciseId': exerciseId,
        'rating': rating,
        'comment': comment.trim(),
      });
    }
    _pendingSyncCount = await _db.getSyncQueueCount();
    notifyListeners();
  }

  Future<void> voteReviewHelpful(ExerciseReviewRecord review) async {
    final updated = ExerciseReviewRecord(
      localId: review.localId,
      remoteId: review.remoteId,
      exerciseId: review.exerciseId,
      author: review.author,
      rating: review.rating,
      comment: review.comment,
      helpful: review.helpful + 1,
      createdAt: review.createdAt,
      pending: review.pending,
    );
    await _db.upsertReview(updated);
    _reviewsByExercise[review.exerciseId] =
        await _db.getReviews(review.exerciseId);
    notifyListeners();
    if (isCloudUser && _isOnline && review.remoteId != null) {
      unawaited(_api.markReviewHelpful(review.remoteId!).catchError((_) {}));
    }
  }

  // ---- ACHIEVEMENTS, WEEKLY PROGRESS REPORT & FITNESS INTELLIGENCE ----
  void _recomputeOfflineDerivedInsights() {
    _achievements = _buildLocalAchievements();
    _weeklyReport = _buildLocalReport('week');
    _intelligenceData = _buildLocalIntelligence();
    _todaysSuggestion ??= _buildOfflineTodaySuggestion();
  }

  List<AchievementRecord> _buildLocalAchievements() {
    final totalW = _workouts.length;
    final totalVol = totalVolumeAllTime.round();
    final streak = currentStreakDays;
    final totalMeals = _meals.length;
    final prsCount = _personalRecords.length;

    return [
      AchievementRecord(
        id: 'first-workout',
        title: 'First Rep',
        description: 'Complete your first logged workout session',
        category: 'Consistency',
        tier: 'Bronze',
        unlocked: totalW >= 1,
        progress: totalW.clamp(0, 1),
        target: 1,
      ),
      AchievementRecord(
        id: 'ten-workouts',
        title: 'Iron Habit',
        description: 'Complete 10 workout sessions',
        category: 'Consistency',
        tier: 'Silver',
        unlocked: totalW >= 10,
        progress: totalW.clamp(0, 10),
        target: 10,
      ),
      AchievementRecord(
        id: 'fifty-workouts',
        title: 'Gym Regular',
        description: 'Complete 50 workout sessions',
        category: 'Consistency',
        tier: 'Gold',
        unlocked: totalW >= 50,
        progress: totalW.clamp(0, 50),
        target: 50,
      ),
      AchievementRecord(
        id: 'streak-7',
        title: 'Week Warrior',
        description: 'Maintain a 7-day active training streak',
        category: 'Streak',
        tier: 'Silver',
        unlocked: streak >= 7,
        progress: streak.clamp(0, 7),
        target: 7,
      ),
      AchievementRecord(
        id: 'streak-30',
        title: 'Unstoppable 30',
        description: 'Reach a 30-day workout & check-in streak',
        category: 'Streak',
        tier: 'Platinum',
        unlocked: streak >= 30,
        progress: streak.clamp(0, 30),
        target: 30,
      ),
      AchievementRecord(
        id: 'volume-10k',
        title: '10 Ton Club',
        description: 'Lift 10,000 kg cumulative training volume',
        category: 'Volume',
        tier: 'Bronze',
        unlocked: totalVol >= 10000,
        progress: totalVol.clamp(0, 10000),
        target: 10000,
      ),
      AchievementRecord(
        id: 'volume-100k',
        title: 'Heavy Iron Titan',
        description: 'Lift 100,000 kg lifetime volume',
        category: 'Volume',
        tier: 'Gold',
        unlocked: totalVol >= 100000,
        progress: totalVol.clamp(0, 100000),
        target: 100000,
      ),
      AchievementRecord(
        id: 'pr-hunter',
        title: 'PR Hunter',
        description: 'Set personal records across 5 distinct exercises',
        category: 'Strength',
        tier: 'Silver',
        unlocked: prsCount >= 5,
        progress: prsCount.clamp(0, 5),
        target: 5,
      ),
      AchievementRecord(
        id: 'fuel-master',
        title: 'Macro Tracker',
        description: 'Log 15 meals in the Nutrition Tracker',
        category: 'Nutrition',
        tier: 'Bronze',
        unlocked: totalMeals >= 15,
        progress: totalMeals.clamp(0, 15),
        target: 15,
      ),
    ];
  }

  WeeklyProgressReportRecord _buildLocalReport(String range) {
    final days = range == 'month' ? 30 : 7;
    final now = DateTime.now();
    final cutoff = now.subtract(Duration(days: days));
    final prevCutoff = cutoff.subtract(Duration(days: days));

    final curWorkouts =
        _workouts.where((w) => w.completedAt.isAfter(cutoff)).toList();
    final prevWorkouts = _workouts
        .where((w) =>
            w.completedAt.isAfter(prevCutoff) && !w.completedAt.isAfter(cutoff))
        .toList();
    final curMeals = _meals.where((m) => m.consumedAt.isAfter(cutoff)).toList();
    final prevMeals = _meals
        .where((m) =>
            m.consumedAt.isAfter(prevCutoff) && !m.consumedAt.isAfter(cutoff))
        .toList();

    final curVol = curWorkouts.fold<double>(0, (s, w) => s + w.totalVolume);
    final prevVol = prevWorkouts.fold<double>(0, (s, w) => s + w.totalVolume);
    final curDur = curWorkouts.fold<int>(0, (s, w) => s + w.durationMinutes);
    final curCalBurned = curWorkouts.fold<int>(0, (s, w) => s + w.calories);
    final totalCalIn = curMeals.fold<double>(0, (s, m) => s + m.calories);
    final totalProIn = curMeals.fold<double>(0, (s, m) => s + m.protein);
    final prevProIn = prevMeals.fold<double>(0, (s, m) => s + m.protein);

    String pct(double cur, double prev) {
      if (prev <= 0) return cur > 0 ? '+100%' : '0%';
      final p = (((cur - prev) / prev) * 100).round();
      return '${p >= 0 ? '+' : ''}$p%';
    }

    final exFreq = <String, int>{};
    final muscleFreq = <String, int>{};
    for (final w in curWorkouts) {
      for (final ex in w.exercises) {
        exFreq[ex.exerciseName] = (exFreq[ex.exerciseName] ?? 0) + 1;
        final m = ex.muscle.isEmpty ? 'Full Body' : ex.muscle;
        muscleFreq[m] = (muscleFreq[m] ?? 0) + 1;
      }
    }
    final topEx = exFreq.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final mTotal = muscleFreq.values.fold<int>(0, (s, v) => s + v);
    final mDist = mTotal == 0
        ? <String, int>{}
        : muscleFreq.map((k, v) => MapEntry(k, ((v / mTotal) * 100).round()));

    final wMetrics = _bodyMetrics.where((b) => b.date.isAfter(cutoff)).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final wDelta = wMetrics.length >= 2
        ? double.parse(
            (wMetrics.last.weight - wMetrics.first.weight).toStringAsFixed(1))
        : 0.0;
    final diffW = curWorkouts.length - prevWorkouts.length;

    return WeeklyProgressReportRecord(
      period: days == 30 ? 'Last 30 Days' : 'Last 7 Days',
      range: range,
      workoutsCompleted: curWorkouts.length,
      totalVolume: curVol,
      totalDuration: curDur,
      caloriesBurned: curCalBurned,
      mealsLogged: curMeals.length,
      avgDailyCalories: (totalCalIn / days).round(),
      avgDailyProtein: (totalProIn / days).round(),
      weightChange: wDelta,
      prsSet: _personalRecords.values
          .where((p) => p.achievedAt.isAfter(cutoff))
          .length,
      streakDays: currentStreakDays,
      topExercises: topEx.take(3).map((e) => e.key).toList(),
      muscleDistribution: mDist,
      deltaWorkouts: '${diffW >= 0 ? '+' : ''}$diffW',
      deltaVolume: pct(curVol, prevVol),
      deltaProtein: pct(totalProIn, prevProIn),
    );
  }

  Map<String, dynamic> _buildOfflineTodaySuggestion() {
    if (_plans.isNotEmpty) {
      final p = _plans.first;
      return {
        'title': p.name,
        'reason': 'Ready offline from your saved workout plans',
        'estimatedDuration': (p.exercises.length * 10).clamp(25, 90),
        'exercises': p.exercises.map((e) => e.name).toList(),
      };
    }
    return {
      'title': 'Push Day Strength',
      'reason': 'Balanced compound upper-body push session',
      'estimatedDuration': 45,
      'exercises': [
        'Barbell Bench Press',
        'Overhead Press',
        'Incline Dumbbell Press'
      ],
    };
  }

  Map<String, dynamic> _buildLocalIntelligence() {
    final muscleCounts = <String, int>{};
    for (final w in _workouts.take(14)) {
      for (final ex in w.exercises) {
        final m = ex.muscle.trim().isEmpty ? 'Full Body' : ex.muscle;
        muscleCounts[m] = (muscleCounts[m] ?? 0) + ex.sets.length;
      }
    }
    final overloadHints = <String>[];
    for (final pr in _personalRecords.values.take(3)) {
      final nextW = (pr.maxWeight + 2.5);
      overloadHints.add(
          '${pr.exerciseName}: aim for ${nextW.toStringAsFixed(1)}kg x ${pr.maxReps} reps');
    }
    return {
      'todayFocus': _todaysSuggestion ?? _buildOfflineTodaySuggestion(),
      'progressiveOverload': overloadHints,
      'muscleBalance': muscleCounts,
      'recoveryTip': _workouts.isEmpty
          ? 'Log your first session to unlock personalized overload & balance cues.'
          : (weeklyWorkouts >= 5
              ? 'High weekly volume detected ($weeklyWorkouts sessions) — prioritize sleep & hydration today.'
              : 'Recovery capacity looks strong — push for +1 rep or +2.5kg on compound lifts.'),
    };
  }

  Future<void> loadAchievements() async {
    _achievements = _buildLocalAchievements();
    if (isCloudUser && _isOnline) {
      try {
        final list = await _api.fetchAchievements();
        if (list.isNotEmpty) {
          _achievements = list
              .map((e) => AchievementRecord.fromJson(
                  Map<String, dynamic>.from(e as Map)))
              .toList();
        }
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<WeeklyProgressReportRecord> loadWeeklyReport(
      {String range = 'week'}) async {
    _weeklyReport = _buildLocalReport(range);
    if (isCloudUser && _isOnline) {
      try {
        final reportMap = await _api.fetchWeeklyReport(range: range);
        if (reportMap.isNotEmpty) {
          _weeklyReport = WeeklyProgressReportRecord.fromJson(reportMap);
        }
      } catch (_) {}
    }
    notifyListeners();
    return _weeklyReport!;
  }

  Future<void> loadIntelligence() async {
    _intelligenceData = _buildLocalIntelligence();
    if (isCloudUser && _isOnline) {
      try {
        final todayRes = await _api.fetchTodaysWorkoutSuggestion();
        if (todayRes['suggestion'] is Map) {
          _todaysSuggestion =
              Map<String, dynamic>.from(todayRes['suggestion'] as Map);
        }
      } catch (_) {}
      try {
        final rec = await _api.fetchIntelligenceRecommendations();
        if (rec.isNotEmpty) {
          _intelligenceData = {..._buildLocalIntelligence(), ...rec};
        }
      } catch (_) {}
    }
    notifyListeners();
  }

  // ---- CARDIO & STEP TRACKING ----
  void _wireStepTracker() {
    _steps.onStatusChanged = () {
      notifyListeners();
    };
    _steps.onSteps = (count, timestamp, sampleExact) {
      if ((!_dailyStepTracking && !_cardioRunning) || !isLoggedIn) return;
      final segmentStart = _cardioStepSegmentStarted;
      // A step is itself movement, so steps always count while recording
      // and they lift auto-pause.
      final inActivity = _cardioRunning &&
          cardioUsesSteps &&
          segmentStart != null &&
          !timestamp.isBefore(segmentStart);
      if (!inActivity && !_dailyStepTracking) return;
      if (inActivity) {
        _cardioSteps = (_cardioSteps + count).clamp(0, 250000);
        if (count > 0) _cardioLastStepAt = DateTime.now();
      }
      final key = StepTrackerService.dateKeyFor(timestamp);
      final existing = _dailySteps.firstWhere(
        (record) => record.dateKey == key,
        orElse: () => DailyStepRecord(dateKey: key, updatedAt: timestamp),
      );
      final measured = (existing.measuredSteps + count).clamp(0, 250000);
      final accepted = measured - existing.measuredSteps;
      final hours = {...existing.hourlyMeasuredSteps};
      if (sampleExact && accepted > 0) {
        final hour = timestamp.toLocal().hour;
        hours.update(hour, (previous) => previous + accepted,
            ifAbsent: () => accepted);
        if (inActivity) {
          final cutoff = timestamp.subtract(const Duration(seconds: 30));
          _recentCardioSteps.removeWhere((step) => step.isBefore(cutoff));
          _recentCardioSteps.add(timestamp);
        }
      }
      final total = measured + existing.manualSteps;
      _queueSensorStep(existing.copyWith(
        measuredSteps: measured,
        hourlyMeasuredSteps: hours,
        goalSteps: _dailyStepGoal,
        distanceKm: estimateDistanceKmForSteps(total),
        caloriesBurned: estimateCaloriesForSteps(total),
        source: existing.manualSteps > 0 ? 'hybrid' : 'device_sensor',
        updatedAt: timestamp,
        synced: false,
      ));
    };
  }

  Future<void> _resumeDailySteps() async {
    if (!_dailyStepTracking ||
        !_steps.supported ||
        _steps.isListening ||
        !isLoggedIn) {
      return;
    }
    try {
      if (await _steps.requestPermission(prompt: false) &&
          _dailyStepTracking &&
          isLoggedIn) {
        _steps.startRecording();
      }
    } catch (error) {
      debugPrint('Unable to resume daily steps: ${error.runtimeType}');
    }
  }

  Future<bool> setDailyStepTracking(bool enabled) async {
    if (_changingDailyStepTracking) return false;
    _changingDailyStepTracking = true;
    notifyListeners();
    try {
      if (enabled && !_steps.isListening && !await _steps.requestPermission()) {
        return false;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('daily_steps_tracking', enabled);
      _dailyStepTracking = enabled;
      if (enabled) return _steps.startRecording();
      if (!_cardioRunning || !cardioUsesSteps) await _steps.stopRecording();
      return true;
    } catch (error) {
      debugPrint('Unable to change daily step tracking: ${error.runtimeType}');
      return false;
    } finally {
      _changingDailyStepTracking = false;
      notifyListeners();
    }
  }

  void _scheduleStepUpload() {
    if (!isCloudUser || !_isOnline || _stepUploadTimer != null) return;
    _stepUploadTimer = Timer(const Duration(seconds: 15), () {
      _stepUploadTimer = null;
      unawaited(_uploadRecordedSteps());
    });
  }

  Future<void> _uploadRecordedSteps() async {
    if (_uploadingSteps || !isCloudUser || !_isOnline) return;
    if (_activeSync != null) {
      _scheduleStepUpload();
      return;
    }
    _uploadingSteps = true;
    final owner = _currentUser?.id;
    try {
      await _dailyStepWrites;
      for (final item in await _db.getSyncQueue()) {
        if (owner != _currentUser?.id || !_isOnline) return;
        if (item['entity_type'] != 'cardio_steps') continue;
        final payload =
            jsonDecode(item['payload_json'] as String) as Map<String, dynamic>;
        final uploaded = await _api.upsertDailySteps(payload);
        if (owner != _currentUser?.id) return;
        if (uploaded != null) {
          await _db.removeSyncItem(item['id'] as int);
        } else {
          _scheduleStepUpload();
        }
      }
      _pendingSyncCount = await _db.getSyncQueueCount();
      notifyListeners();
    } catch (error) {
      debugPrint('Step upload deferred: ${error.runtimeType}');
      _scheduleStepUpload();
    } finally {
      _uploadingSteps = false;
    }
  }

  void _wireGpsTracker() {
    _gps.onChanged = () {
      if (_cardioHasActiveSession) {
        unawaited(_persistActiveCardioSession());
      }
      notifyListeners();
    };
  }

  // ---- PUSH NOTIFICATIONS (FCM) ----
  static const _workoutReminderKey = 'workout_reminder_schedule';

  Future<WorkoutReminderSchedule> loadWorkoutReminderSchedule() async {
    final data = await _db.getKV(_workoutReminderKey);
    return data == null
        ? const WorkoutReminderSchedule()
        : WorkoutReminderSchedule.fromJson(
            Map<String, dynamic>.from(jsonDecode(data) as Map),
          );
  }

  Future<void> saveWorkoutReminderSchedule(WorkoutReminderSchedule next) async {
    final previous = await loadWorkoutReminderSchedule();
    try {
      await _fcm.applyWorkoutReminderSchedule(next);
      await _db.setKV(_workoutReminderKey, jsonEncode(next.toJson()));
      unawaited(_cloudSave('workout_reminders', next.toJson()));
    } on WorkoutReminderPermissionException {
      rethrow;
    } catch (_) {
      try {
        await _fcm.applyWorkoutReminderSchedule(previous,
            requestPermissions: false);
      } catch (_) {}
      rethrow;
    }
  }

  Future<void> _notificationWrites = Future.value();

  Future<List<TrainingNotificationRecord>> _readTrainingNotifications(
      String key) async {
    final data = await _db.getKV(key);
    if (data == null) return [];
    final rows = jsonDecode(data) as List;
    return [
      for (final row in rows)
        TrainingNotificationRecord.fromJson(
            Map<String, dynamic>.from(row as Map)),
    ];
  }

  Future<List<TrainingNotificationRecord>> loadTrainingNotifications() async {
    final user = _currentUser;
    if (user == null || user.isOfflineGuest) return [];
    await _notificationWrites;
    return _readTrainingNotifications('notification_inbox_${user.id}');
  }

  void _wireFcmListeners() {
    _fcm.onNotificationReceived = (alert) {
      final user = _currentUser;
      if (user == null || user.isOfflineGuest) return;
      final key = 'notification_inbox_${user.id}';
      _notificationWrites = _notificationWrites.then((_) async {
        final previous = await _readTrainingNotifications(key);
        if (previous.any((item) => item.id == alert.id)) return;
        await _db.setKV(
            key,
            jsonEncode([
              alert.toJson(),
              for (final item in previous.take(99)) item.toJson(),
            ]));
      }).catchError((Object error, StackTrace trace) {
        debugPrint(
            'Could not store a training notification: ${error.runtimeType}');
      });
    };
    _fcm.onStatusChanged = () {
      notifyListeners();
    };
    _fcm.onNotificationTapped = (target) {
      _pendingNotificationRoute = target;
      notifyListeners();
    };
    _fcm.onTokenRefreshForSync = (newToken) async {
      await _registerTokenForCurrentCloudUser(newToken);
    };
  }

  NotificationRouteTarget? consumePendingNotificationRoute() {
    final target = _pendingNotificationRoute;
    _pendingNotificationRoute = null;
    return target;
  }

  Future<bool> _registerTokenForCurrentCloudUser(String token) async {
    if (!isCloudUser || !_settings.pushNotifications) return false;
    final clean = token.trim();
    if (clean.isEmpty) return false;

    final payload = {
      'token': clean,
      'platform': _fcm.platformName,
      if (_fcm.deviceId != null) 'deviceId': _fcm.deviceId,
      'appVersion': '1.0.0',
    };

    if (_isOnline) {
      final ok = await _api.registerFcmToken(
        token: clean,
        platform: _fcm.platformName,
        deviceId: _fcm.deviceId,
        appVersion: '1.0.0',
      );
      if (ok) {
        await loadNotificationStatus();
        return true;
      }
    }
    await _db.enqueueSync('fcm_register', 'active-device', payload);
    _pendingSyncCount = await _db.getSyncQueueCount();
    notifyListeners();
    return false;
  }

  Future<bool> _syncFcmForCurrentSession(
      {bool requestPermissionIfNeeded = false}) async {
    final user = _currentUser;
    if (!isCloudUser || user == null) {
      await _fcm.clearAccountRegistrationState();
      return false;
    }

    if (!_settings.pushNotifications) {
      await _fcm.markPreferencesPaused();
      return false;
    }

    return _fcm.syncForAuthenticatedUser(
      userId: user.id,
      pushEnabled: _settings.pushNotifications,
      requestPermissionIfNeeded: requestPermissionIfNeeded,
      registerOnBackend: ({
        required String token,
        required String platform,
        required String deviceId,
      }) async {
        final payload = {
          'token': token,
          'platform': platform,
          'deviceId': deviceId,
          'appVersion': '1.0.0',
        };
        if (_isOnline) {
          final ok = await _api.registerFcmToken(
            token: token,
            platform: platform,
            deviceId: deviceId,
            appVersion: '1.0.0',
          );
          if (ok) {
            await loadNotificationStatus();
            return true;
          }
        }
        await _db.enqueueSync('fcm_register', 'active-device', payload);
        _pendingSyncCount = await _db.getSyncQueueCount();
        return false;
      },
    );
  }

  Future<void> _unregisterFcmTokenBeforeAuthClear(
      {bool keepSignedInState = false}) async {
    try {
      if (isCloudUser && _isOnline) {
        final knownToken = await _fcm.getKnownToken();
        if (knownToken != null && knownToken.isNotEmpty) {
          await _api.unregisterFcmToken(token: knownToken);
        }
      }
    } catch (_) {}
    if (!keepSignedInState) {
      await _fcm.clearAccountRegistrationState();
    }
  }

  Future<bool> requestNotificationPermission() async {
    if (!isCloudUser) {
      return _fcm.syncForAuthenticatedUser(
        userId: 'local',
        pushEnabled: true,
        requestPermissionIfNeeded: true,
        registerOnBackend: ({
          required String token,
          required String platform,
          required String deviceId,
        }) async =>
            false,
      );
    }
    return _syncFcmForCurrentSession(requestPermissionIfNeeded: true);
  }

  Future<bool> openAppNotificationSettings() =>
      _fcm.openSystemNotificationSettings();

  Future<void> loadNotificationStatus() async {
    if (!isCloudUser || !_isOnline) return;
    final statusMap = await _api.fetchNotificationStatus();
    if (statusMap == null) return;
    final firebaseMap = statusMap['firebase'] is Map
        ? Map<String, dynamic>.from(statusMap['firebase'] as Map)
        : null;
    if (firebaseMap != null) {
      _backendFcmConfigured = firebaseMap['configured'] == true;
    }
    if (statusMap['registeredDevicesCount'] is num) {
      _registeredDevicesCount =
          (statusMap['registeredDevicesCount'] as num).toInt();
    }
    notifyListeners();
  }

  Future<({bool success, String message})> sendTestPushNotification() async {
    if (!isCloudUser) {
      return (success: false, message: 'Sign in to test push notifications.');
    }
    if (!_isOnline) {
      return (
        success: false,
        message: 'Connect to the internet before sending a test push.'
      );
    }
    try {
      final res = await _api.sendTestPushNotification();
      return (
        success: res['success'] == true,
        message:
            (res['message'] ?? 'Unable to send test notification.').toString(),
      );
    } catch (e) {
      return (
        success: false,
        message: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  void _ensureCardioTicker() {
    _cardioTicker?.cancel();
    if (!_cardioRunning) return;
    _cardioLastTickAt = DateTime.now();
    _cardioTicker = Timer.periodic(const Duration(seconds: 1), (timer) {
      _tickCardioMovingTime();
      if (timer.tick % 5 == 0) unawaited(_persistActiveCardioSession());
      notifyListeners();
    });
  }

  Future<void> _persistActiveCardioSession() {
    final snapshot = _cardioHasActiveSession
        ? jsonEncode({
            'activityType': _cardioActivityType,
            'intensity': _cardioIntensity,
            'trackGps': _cardioTrackGps,
            'autoPause': _cardioAutoPause,
            'recordingId': _cardioRecordingId,
            'steps': _cardioSteps,
            'accumulatedMs': _recordedCardioMs,
            'movingMs': _cardioMovingMs,
            'startedAt': _cardioStartedAt?.toUtc().toIso8601String(),
            'distanceMeters': _gps.totalDistanceMeters,
            'routePoints': _gps.routePoints.map((p) => p.toJson()).toList(),
          })
        : '';
    final write = _cardioDraftWrites
        .then((_) => _db.setKV('active_cardio_timer', snapshot));
    _cardioDraftWrites = write.catchError((Object error) {
      debugPrint('Unable to save cardio draft: $error');
    });
    return write;
  }

  Future<void> _restoreActiveCardioSession() async {
    final raw = await _db.getKV('active_cardio_timer');
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final recordingId = map['recordingId'] as String?;
      if (recordingId != null) {
        try {
          if (await _db.hasSavedCardioSession(recordingId)) {
            await _db.setKV('active_cardio_timer', '');
            return;
          }
        } catch (error) {
          debugPrint(
              'Unable to check whether a cardio draft was saved: $error');
          return;
        }
      }
      _cardioActivityType = (map['activityType'] ?? 'Running').toString();
      _cardioIntensity = (map['intensity'] ?? 'Moderate').toString();
      _cardioTrackGps = map['trackGps'] == true;
      _cardioStartedAt = DateTime.tryParse(map['startedAt']?.toString() ?? '');
      _cardioAutoPause = map['autoPause'] == true;
      _cardioAccumulatedMs = (map['accumulatedMs'] as num?)?.toInt() ?? 0;
      _cardioMovingMs = (map['movingMs'] as num?)?.toInt() ?? 0;
      _cardioSteps = (map['steps'] as num?)?.toInt() ?? 0;
      _cardioRecordingId =
          recordingId ?? 'cardio-${DateTime.now().microsecondsSinceEpoch}';
      // A new process cannot know when the previous sensor stream ended.
      _cardioHasActiveSession = true;
      final distMeters = (map['distanceMeters'] as num?)?.toDouble() ?? 0.0;
      final pts = (map['routePoints'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => CardioRoutePoint.fromJson(Map<String, dynamic>.from(e)))
          .where((point) => point.lat.abs() <= 90 && point.lng.abs() <= 180)
          .toList();
      if (distMeters > 0 || pts.isNotEmpty) {
        _gps.restorePersistedRoute(distanceMeters: distMeters, points: pts);
      }
    } catch (_) {
      _cardioHasActiveSession = false;
      _cardioRecordingId = null;
      await _db.setKV('active_cardio_timer', '');
    }
  }

  void setCardioActivityAndIntensity(
      {String? activityType, String? intensity}) {
    if (_cardioHasActiveSession || _cardioBusy) return;
    if (activityType != null && activityType.isNotEmpty) {
      _cardioActivityType = activityType;
    }
    if (intensity != null && intensity.isNotEmpty) {
      _cardioIntensity = intensity;
    }
    notifyListeners();
  }

  void setCardioTrackGps(bool enabled) {
    if (_cardioHasActiveSession || _cardioBusy) return;
    _cardioTrackGps = enabled;
    if (!enabled) _cardioAutoPause = false;
    notifyListeners();
  }

  Future<void> openGpsLocationSettings() async {
    await _gps.openDeviceLocationSettings();
  }

  Future<void> openGpsPermissionSettings() async {
    await _gps.openAppPermissionSettings();
  }

  Future<CardioRoutePoint?> previewCardioLocation() async {
    if (_cardioHasActiveSession || _cardioBusy || !_cardioTrackGps) return null;
    _cardioBusy = true;
    notifyListeners();
    try {
      return await _gps.previewLocation();
    } finally {
      _cardioBusy = false;
      notifyListeners();
    }
  }

  /// Fresh fix for the pre-start map without prompting or locking controls.
  Future<CardioRoutePoint?> refineCardioPreview() async {
    if (_cardioHasActiveSession || !_cardioTrackGps) return null;
    return _gps.previewLocation(requestIfNeeded: false);
  }

  Future<bool> toggleCardioTimer() async {
    if (_cardioBusy) return false;
    _cardioBusy = true;
    notifyListeners();
    try {
      if (_cardioRunning) {
        _tickCardioMovingTime();
        _cardioLastTickAt = null;
        _cardioLastStepAt = null;
        _cardioAccumulatedMs = _recordedCardioMs;
        _cardioClock
          ..stop()
          ..reset();
        _cardioRunning = false;
        _recentCardioSteps.clear();
        _cardioTicker?.cancel();
        _cardioStepSegmentStarted = null;
        await Future.wait([
          if (!_dailyStepTracking) _steps.stopRecording(),
          _gps.pauseTracking()
        ]);
        await _persistActiveCardioSession();
        await _dailyStepWrites;
        unawaited(refreshAndSyncAll());
        return true;
      }

      final motionAllowed = cardioUsesSteps &&
          (_steps.isListening || await _steps.requestPermission());
      if (cardioUsesSteps && !motionAllowed && !_cardioTrackGps) return false;
      // Without GPS the activity still records time and steps; the service
      // keeps watching and attaches the route when Location comes back.
      if (_cardioTrackGps &&
          !await _gps.startTracking(activityType: _cardioActivityType) &&
          !motionAllowed) {
        await _gps.pauseTracking();
        return false;
      }

      _cardioRecordingId ??= 'cardio-${DateTime.now().microsecondsSinceEpoch}';
      _cardioHasActiveSession = true;
      _cardioRunning = true;
      _cardioClock.start();
      _cardioStepSegmentStarted = DateTime.now();
      _cardioStartedAt ??= _cardioStepSegmentStarted;
      if (motionAllowed) _steps.startRecording();
      _ensureCardioTicker();
      await _persistActiveCardioSession();
      return true;
    } finally {
      _cardioBusy = false;
      notifyListeners();
    }
  }

  Future<void> resetCardioTimer() async {
    _cardioTicker?.cancel();
    _cardioRunning = false;
    _cardioHasActiveSession = false;
    _cardioClock
      ..stop()
      ..reset();
    _cardioAccumulatedMs = 0;
    _cardioMovingMs = 0;
    _cardioLastTickAt = null;
    _cardioLastStepAt = null;
    _cardioSteps = 0;
    _recentCardioSteps.clear();
    _cardioRecordingId = null;
    _cardioStartedAt = null;
    _cardioStepSegmentStarted = null;
    await Future.wait(
        [if (!_dailyStepTracking) _steps.stopRecording(), _gps.stopAndReset()]);
    await _dailyStepWrites;
    await _persistActiveCardioSession();
    notifyListeners();
  }

  double estimateDistanceKmForSteps(int steps) {
    final heightCm = _currentUser?.heightCm ?? 172.0;
    final strideMeters = (heightCm * 0.415 / 100).clamp(0.55, 0.95);
    return double.parse(((steps * strideMeters) / 1000).toStringAsFixed(2));
  }

  int estimateCaloriesForSteps(int steps) {
    final weightKg = _currentUser?.currentWeightKg ?? 72.0;
    // Honest step-based kcal estimate (~0.04 kcal * (weight/70) per step)
    return ((steps * 0.04) * (weightKg / 70.0)).round();
  }

  Timer? _stepFlushTimer;
  DailyStepRecord? _pendingStepRecord;

  /// Sensor steps arrive one at a time while walking. Keep the in-memory
  /// count current but redraw and write to disk at most every 1.5 seconds.
  void _queueSensorStep(DailyStepRecord record) {
    _dailySteps = [
      record,
      ..._dailySteps.where((item) => item.dateKey != record.dateKey),
    ]..sort((a, b) => b.dateKey.compareTo(a.dateKey));
    final pending = _pendingStepRecord;
    if (pending != null && pending.dateKey != record.dateKey) {
      unawaited(_saveDailyStep(pending));
    }
    _pendingStepRecord = record;
    _stepFlushTimer ??= Timer(const Duration(milliseconds: 1500), () {
      _stepFlushTimer = null;
      final next = _pendingStepRecord;
      _pendingStepRecord = null;
      if (next != null) unawaited(_saveDailyStep(next));
    });
  }

  Future<void> _saveDailyStep(DailyStepRecord record) {
    _dailySteps = [
      record,
      ..._dailySteps.where((item) => item.dateKey != record.dateKey),
    ]..sort((a, b) => b.dateKey.compareTo(a.dateKey));
    notifyListeners();
    final cloud = isCloudUser;
    final write = _dailyStepWrites.then((_) async {
      await _db.upsertDailyStep(record, queueForSync: cloud);
      if (cloud) _scheduleStepUpload();
    });
    _dailyStepWrites = write.catchError((Object error, StackTrace stack) {
      debugPrint('Unable to save daily steps: $error');
    });
    return _dailyStepWrites;
  }

  Future<void> openStepSensorSettings() => _steps.openSystemSettings();

  Future<void> _storeStepGoal(int goal) async {
    await (await SharedPreferences.getInstance())
        .setInt('daily_step_goal', goal);
    await _db.setKV('daily_step_goal', '$goal');
  }

  Future<void> setDailyStepGoal(int goal) async {
    _dailyStepGoal = goal.clamp(1000, 100000);
    notifyListeners();
    await Future.wait([
      _storeStepGoal(_dailyStepGoal),
      _cloudSave('step_goal', _dailyStepGoal),
      _saveDailyStep(todayStepRecord.copyWith(
        goalSteps: _dailyStepGoal,
        updatedAt: DateTime.now(),
        synced: false,
      )),
    ]);
    unawaited(refreshAndSyncAll());
  }

  Future<void> logCardioSession(CardioSessionRecord session) async {
    await _db.upsertCardioSession(session, queueForSync: isCloudUser);
    _cardioSessions = await _db.getCardioSessions(limit: 100);
    _pendingSyncCount = await _db.getSyncQueueCount();
    notifyListeners();
    unawaited(refreshAndSyncAll());
  }

  Future<
      ({
        List<CardioSessionRecord> sessions,
        List<DailyStepRecord> steps,
        List<HydrationRecord> water,
      })> loadActivityHistory() async {
    final owner = _currentUser?.id;
    final (cardio, water) =
        await (loadCardioBackup(), _db.getHydrationHistory()).wait;
    if (owner != _currentUser?.id) {
      throw StateError('Account changed while loading history.');
    }
    return (sessions: cardio.sessions, steps: cardio.steps, water: water);
  }

  Future<({List<CardioSessionRecord> sessions, List<DailyStepRecord> steps})>
      loadCardioBackup() async {
    final ownerId = _currentUser?.id;
    await _dailyStepWrites;
    final (sessions, steps) = await (
      _db.getCardioSessions(limit: null),
      _db.getDailySteps(limit: null),
    ).wait;
    if (_currentUser?.id != ownerId) {
      throw StateError('The active user changed during export.');
    }
    return (sessions: sessions, steps: steps);
  }

  Future<bool> playWorkoutSound(WorkoutSound sound,
      {bool preview = false}) async {
    final owner = currentUser?.id;
    final deadline = liveWorkout.value?.restDeadline;
    bool available() {
      final now = DateTime.now();
      return currentUser?.id == owner &&
          (restCue == RestCue.off ||
              (!WorkoutSounds.nearRestCue(deadline, now) &&
                  !WorkoutSounds.nearRestCue(
                      liveWorkout.value?.restDeadline, now)));
    }

    if (!available()) return false;
    try {
      if (!preview && (await loadFeatureData())[WorkoutSounds.key] != true) {
        return false;
      }
      return await WorkoutSounds.play(sound, canPlay: available);
    } catch (_) {
      return false;
    }
  }

  /// Rest countdown and rest-over sounds. They are part of the rest cue, so
  /// they skip the "don't talk over the rest cue" guard but still follow the
  /// Sounds switch and the Rest cue setting.
  Future<bool> playRestCue(WorkoutSound sound) async {
    if (restCue == RestCue.off) return false;
    try {
      if ((await loadFeatureData())[WorkoutSounds.key] != true) return false;
      return await WorkoutSounds.play(sound, canPlay: () => true);
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, Object?>> loadFeatureData() async {
    final owner = currentUser?.id ?? 'device';
    final data = await _db.featureData(owner);
    if (owner != (currentUser?.id ?? 'device')) {
      throw StateError('Account changed while loading local features.');
    }
    return data;
  }

  Future<Object?> updateFeatureData(
    String feature,
    Object? Function(Object? current) update,
  ) async {
    final owner = currentUser?.id ?? 'device';
    final saved = await _db.updateFeatureData(owner, feature, (current) {
      if (owner != (currentUser?.id ?? 'device')) {
        throw StateError('Account changed while saving local features.');
      }
      return update(current);
    });
    if (owner == (currentUser?.id ?? 'device')) {
      if (feature == GrindHaptics.key ||
          feature == WorkoutSounds.volumeKey ||
          feature == motionKey) {
        _applyFeedbackPrefs(await _db.featureData(owner));
      }
      if (_cloudFeatures.contains(feature)) {
        unawaited(
            _cloudSave('feature:$feature', saved, deleted: saved == null));
      }
      notifyListeners();
    }
    return saved;
  }

  Future<void> deleteCardioSession(CardioSessionRecord session) async {
    await _db.deleteCardioSession(session.localId);
    _cardioSessions = await _db.getCardioSessions(limit: 100);
    if (isCloudUser && session.remoteId != null) {
      await _db.enqueueSync(
          'cardio_delete',
          session.localId,
          _afterUndoWindow(
              {'remoteId': session.remoteId, 'ownerId': _currentUser?.id}));
      _pendingSyncCount = await _db.getSyncQueueCount();
      _sendAfterUndoWindow();
    }
    notifyListeners();
  }

  Future<bool> undoDeleteCardioSession(CardioSessionRecord session) async {
    if (!await _cancelDeferredDelete('cardio_delete', session.localId,
        isCloudUser && session.remoteId != null)) {
      return false;
    }
    await _db.upsertCardioSession(session);
    _cardioSessions = await _db.getCardioSessions(limit: 100);
    _pendingSyncCount = await _db.getSyncQueueCount();
    notifyListeners();
    return true;
  }

  Future<void> loadCardioSummary() async {
    final owner = _currentUser?.id;
    if (!isCloudUser || !_isOnline || _cardioRunning) return;
    await _dailyStepWrites;
    final res = await _api.fetchCardioSummary(days: 30);
    if (res == null || _cardioRunning || owner != _currentUser?.id) return;
    final stepsRaw = (res['dailySteps'] as List?) ?? const [];
    for (final raw in stepsRaw) {
      final item =
          DailyStepRecord.fromJson(Map<String, dynamic>.from(raw as Map));
      if (item.dateKey.isNotEmpty) {
        DailyStepRecord? existing;
        for (final d in _dailySteps) {
          if (d.dateKey == item.dateKey) {
            existing = d;
            break;
          }
        }
        if (existing != null &&
            (existing.totalSteps > item.totalSteps ||
                existing.updatedAt.isAfter(item.updatedAt))) {
          continue;
        }
        await _db.upsertDailyStep(item.copyWith(synced: true));
      }
    }
    final sessionsRaw = (res['sessions'] as List?) ?? const [];
    final onAccount = <String>{};
    final deleting = await _pendingRemoteDeletes('cardio_delete');
    for (final raw in sessionsRaw) {
      final sess =
          CardioSessionRecord.fromJson(Map<String, dynamic>.from(raw as Map));
      if (sess.remoteId case final remoteId?) {
        onAccount.add(remoteId);
        // Deleted here; the account has not heard yet.
        if (deleting.contains(remoteId)) continue;
      }
      await _db.upsertCardioSession(sess.copyWith(synced: true));
    }
    // Removed on another device. Only checked when the server sent the whole
    // 30 days (it sends at most 80), and not at the very edge of the window.
    if (sessionsRaw.length < 80) {
      final edge = DateTime.now().subtract(const Duration(days: 29));
      for (final row in await _db.getCardioSessions(limit: 100)) {
        if (row.remoteId == null || !row.synced) continue;
        if (row.completedAt.isBefore(edge)) continue;
        if (!onAccount.contains(row.remoteId)) {
          await _db.deleteCardioSession(row.localId);
        }
      }
    }
    _dailySteps = await _db.getDailySteps(limit: 366);
    _cardioSessions = await _db.getCardioSessions(limit: 100);
    notifyListeners();
  }

  // ---- REAL-TIME CHAT & COMMUNITY ----
  Future<void> _pruneChats() async {
    final cutoff = DateTime.now().subtract(chatRetention);
    var changed = false;
    for (final entry in _chatByRoom.entries.toList()) {
      final current = entry.value;
      final retained = current
          .where((message) => message.createdAt.isAfter(cutoff))
          .toList();
      if (current.length == retained.length) continue;
      _chatByRoom[entry.key] = retained;
      final lastRead = _chatLastReadMs[entry.key] ?? 0;
      _chatUnreadByRoom[entry.key] = retained
          .where((message) =>
              message.senderId != _currentUser?.id &&
              message.createdAt.millisecondsSinceEpoch > lastRead)
          .length;
      changed = true;
    }
    if (changed) notifyListeners();
    try {
      await _db.pruneExpiredChats();
    } catch (error) {
      debugPrint('Could not remove expired messages: $error');
    }
  }

  Future<void> _markRoomRead(String room) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    _chatLastReadMs[room] = nowMs;
    _chatUnreadByRoom[room] = 0;
    await _db.setKV('chat_last_read_$room', nowMs.toString());
  }

  Future<void> setConversationOpen(String? room) async {
    _openConversationRoom = room;
    FcmService.instance.activeChatRoom = room;
    if (room != null) {
      await _markRoomRead(room);
      notifyListeners();
    }
  }

  Future<void> loadChatRooms() async {
    if (!isCloudUser || !_isOnline) return;
    try {
      final res = await _api.fetchChatRooms();
      final rawRooms = (res['rooms'] as List?) ?? const [];
      if (rawRooms.isNotEmpty) {
        _chatRooms = rawRooms
            .map((e) =>
                ChatRoomInfo.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      if (res['onlineCount'] is num) {
        _onlineAthletes = (res['onlineCount'] as num).toInt();
      }
      for (final roomInfo in _chatRooms) {
        if (!_chatByRoom.containsKey(roomInfo.id)) {
          _chatByRoom[roomInfo.id] = await _db.getChatMessages(roomInfo.id);
        }
        if (_socket.isConnected) {
          _socket.joinRoom(roomInfo.id);
        }
      }
      notifyListeners();
    } catch (_) {}
    await loadConversations();
  }

  Future<void> switchChatRoom(String room) async {
    _activeChatRoom = room;
    _socket.joinRoom(room);
    await _markRoomRead(room);
    _chatByRoom[room] = await _db.getChatMessages(room);
    notifyListeners();
    if (isCloudUser && _isOnline) {
      await loadChatRoomMessages(room);
    }
  }

  Future<void> loadChatRoomMessages(String room) async {
    if (!_canAccessChatRoom(room) || _chatLoadingByRoom[room] == true) return;
    final viewer = _currentUser?.id;
    if (room.startsWith('dm:')) {
      _chatByRoom[room] ??= await _db.getChatMessages(room);
      if (!isCloudUser || !_isOnline) notifyListeners();
    }
    if (!isCloudUser || !_isOnline) return;
    _chatLoadingByRoom[room] = true;
    _chatErrorByRoom[room] = null;
    notifyListeners();
    try {
      final page = await _api.fetchChatMessagesPage(room, limit: 50);
      if (_currentUser?.id != viewer) return;
      final list = (page['messages'] as List?) ?? const [];
      _chatHasMoreByRoom[room] = page['hasMore'] == true;
      for (final raw in list) {
        final m =
            ChatMessageRecord.fromJson(Map<String, dynamic>.from(raw as Map))
                .copyWith(
                    pending: false,
                    sendStatus: ChatSendStatus.sent,
                    clearError: true);
        if (m.message.isNotEmpty) {
          await _db.upsertChatMessage(m);
        }
      }
      _chatByRoom[room] = await _db.getChatMessages(room);
      if (_openConversationRoom != room) {
        final lastRead = _chatLastReadMs[room] ?? 0;
        if (lastRead > 0) {
          final uid = _currentUser?.id;
          _chatUnreadByRoom[room] = (_chatByRoom[room] ?? const [])
              .where((m) =>
                  m.createdAt.millisecondsSinceEpoch > lastRead &&
                  m.senderId != uid)
              .length;
        }
      }
    } catch (e) {
      _chatErrorByRoom[room] = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _chatLoadingByRoom[room] = false;
      notifyListeners();
    }
  }

  Future<void> loadOlderChatMessages(String room) async {
    if (!isCloudUser || !_isOnline) return;
    if (_chatLoadingMoreByRoom[room] == true) return;
    final current = _chatByRoom[room] ?? const <ChatMessageRecord>[];
    if (current.isEmpty) return;

    final oldest = current.first;
    final cursor = oldest.remoteId?.isNotEmpty == true
        ? oldest.remoteId!
        : oldest.createdAt.toIso8601String();

    _chatLoadingMoreByRoom[room] = true;
    _chatErrorByRoom[room] = null;
    notifyListeners();
    try {
      final page =
          await _api.fetchChatMessagesPage(room, before: cursor, limit: 50);
      final list = (page['messages'] as List?) ?? const [];
      _chatHasMoreByRoom[room] = page['hasMore'] == true;
      for (final raw in list) {
        final m =
            ChatMessageRecord.fromJson(Map<String, dynamic>.from(raw as Map))
                .copyWith(
                    pending: false,
                    sendStatus: ChatSendStatus.sent,
                    clearError: true);
        if (m.message.isNotEmpty) {
          await _db.upsertChatMessage(m);
        }
      }
      _chatByRoom[room] = await _db.getChatMessages(room,
          limit: current.length + list.length + 20);
    } catch (e) {
      _chatErrorByRoom[room] = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _chatLoadingMoreByRoom[room] = false;
      notifyListeners();
    }
  }

  void emitTyping(String room, bool isTyping) {
    if (!isCloudUser ||
        !_isOnline ||
        _currentUser == null ||
        room.startsWith('dm:')) {
      return;
    }
    _socket.sendTyping(room, _currentUser!.name, isTyping);
  }

  Future<bool> sendChatMessage(String room, String text,
      {String type = 'text'}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    if (!_canAccessChatRoom(room)) {
      throw Exception('This conversation is unavailable.');
    }
    if (trimmed.length > 1500) {
      throw Exception('Message cannot exceed 1,500 characters.');
    }
    if (containsObjectionableUgc(trimmed)) {
      throw Exception(
          'Message violates GRIND-X Community Guidelines. Harassment, hate speech, and threats are prohibited.');
    }

    final now = DateTime.now();
    final dedupKey = '$room|$type|$trimmed';
    if (_lastChatSubmitKey == dedupKey &&
        _lastChatSubmitAt != null &&
        now.difference(_lastChatSubmitAt!).inMilliseconds < 900) {
      return false;
    }
    _lastChatSubmitKey = dedupKey;
    _lastChatSubmitAt = now;

    final user = _currentUser ?? UserProfile.offlineGuest();
    final clientId = 'msg-${now.millisecondsSinceEpoch}-${user.id}';
    final localMsg = ChatMessageRecord(
      localId: clientId,
      room: room,
      senderId: user.id,
      senderName: user.name,
      message: trimmed,
      messageType: type,
      createdAt: now,
      pending: true,
      sendStatus: isCloudUser && _isOnline
          ? ChatSendStatus.sending
          : ChatSendStatus.failed,
      errorMessage: !isCloudUser
          ? 'Sign in to send messages.'
          : (!_isOnline ? 'Offline: tap retry when back online.' : null),
    );

    await _db.upsertChatMessage(localMsg);
    final current = List<ChatMessageRecord>.from(_chatByRoom[room] ?? const []);
    current.add(localMsg);
    _chatByRoom[room] = current;
    _touchConversation(localMsg, peerName: _pendingPeerNames[room]);
    notifyListeners();

    return _deliverChatMessage(localMsg);
  }

  Future<bool> retryChatMessage(ChatMessageRecord failedMsg) async {
    final updated = failedMsg.copyWith(
      pending: true,
      sendStatus: ChatSendStatus.sending,
      clearError: true,
    );
    await _db.upsertChatMessage(updated);
    final list =
        List<ChatMessageRecord>.from(_chatByRoom[updated.room] ?? const []);
    final idx = list.indexWhere((m) => m.localId == updated.localId);
    if (idx >= 0) list[idx] = updated;
    _chatByRoom[updated.room] = list;
    notifyListeners();
    return _deliverChatMessage(updated);
  }

  Future<bool> _deliverChatMessage(ChatMessageRecord msg) async {
    if (!_canAccessChatRoom(msg.room) ||
        msg.senderId != _currentUser?.id ||
        !msg.createdAt.isAfter(DateTime.now().subtract(chatRetention))) {
      return false;
    }
    if (!isCloudUser) {
      final blocked = msg.copyWith(
        pending: true,
        sendStatus: ChatSendStatus.failed,
        errorMessage: 'Cloud sign-in required to deliver messages.',
      );
      await _updateLocalChatMessage(blocked);
      return false;
    }

    if (!_isOnline) {
      await _db.enqueueSync('chat', msg.localId, msg.toJson());
      _pendingSyncCount = await _db.getSyncQueueCount();
      final queued = msg.copyWith(
        pending: true,
        sendStatus: ChatSendStatus.failed,
        errorMessage: 'Offline — queued for sync (or tap to retry).',
      );
      await _updateLocalChatMessage(queued);
      return false;
    }

    if (_socket.isConnected) {
      final completer = Completer<bool>();
      _socket.sendChatMessage(
        room: msg.room,
        message: msg.message,
        senderName: msg.senderName,
        clientMessageId: msg.localId,
        messageType: msg.messageType,
        onAck: (response) async {
          if (completer.isCompleted) return;
          if (response?['success'] == true && response?['data'] is Map) {
            final sent = ChatMessageRecord.fromJson(response!).copyWith(
              pending: false,
              sendStatus: ChatSendStatus.sent,
              clearError: true,
            );
            await _updateLocalChatMessage(sent);
            if (!completer.isCompleted) completer.complete(true);
          } else {
            final restOk = await _sendChatViaRestFallback(msg);
            if (!completer.isCompleted) completer.complete(restOk);
          }
        },
      );
      return completer.future.timeout(
        const Duration(seconds: 6),
        onTimeout: () => _sendChatViaRestFallback(msg),
      );
    }

    return _sendChatViaRestFallback(msg);
  }

  Future<bool> _sendChatViaRestFallback(ChatMessageRecord msg) async {
    try {
      final res = await _api.sendChatMessageRest(msg.toJson());
      final dataMap = (res['data'] as Map?) ?? {};
      final saved =
          ChatMessageRecord.fromJson(Map<String, dynamic>.from(dataMap))
              .copyWith(
        pending: false,
        sendStatus: ChatSendStatus.sent,
        clearError: true,
      );
      await _updateLocalChatMessage(saved);
      return true;
    } catch (e) {
      final failed = msg.copyWith(
        pending: true,
        sendStatus: ChatSendStatus.failed,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      await _updateLocalChatMessage(failed);
      return false;
    }
  }

  Future<void> _updateLocalChatMessage(ChatMessageRecord updated) async {
    await _db.upsertChatMessage(updated);
    final list =
        List<ChatMessageRecord>.from(_chatByRoom[updated.room] ?? const []);
    final idx = list.indexWhere(
      (m) =>
          m.localId == updated.localId ||
          (updated.remoteId != null && m.remoteId == updated.remoteId),
    );
    if (idx >= 0) {
      list[idx] = updated;
    } else {
      list.add(updated);
    }
    _chatByRoom[updated.room] = list;
    notifyListeners();
  }

  Future<void> deleteOwnChatMessage(ChatMessageRecord msg) async {
    await _db.deleteChatMessage(msg.localId);
    final list =
        List<ChatMessageRecord>.from(_chatByRoom[msg.room] ?? const []);
    list.removeWhere((m) =>
        m.localId == msg.localId ||
        (msg.remoteId != null && m.remoteId == msg.remoteId));
    _chatByRoom[msg.room] = list;
    notifyListeners();
    if (isCloudUser && _isOnline && msg.remoteId != null) {
      unawaited(_api.deleteChatMessage(msg.remoteId!).catchError((_) {}));
    }
  }

  Future<void> loadCommunityPosts() async {
    _communityPosts = await _db.getCommunityPosts();
    _communityError = null;
    if (isCloudUser && _isOnline && _communityPosts.isEmpty) {
      _communityLoading = true;
    }
    notifyListeners();
    if (!isCloudUser || !_isOnline) {
      _communityLoading = false;
      return;
    }
    try {
      final list = await _api.fetchPosts();
      final uid = _currentUser?.id;
      for (final raw in list) {
        final p = CommunityPostRecord.fromJson(
            Map<String, dynamic>.from(raw as Map),
            currentUserId: uid);
        await _db.upsertCommunityPost(p);
      }
      _communityPosts = await _db.getCommunityPosts();
      _communityError = null;
    } catch (e) {
      _communityError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _communityLoading = false;
      notifyListeners();
    }
  }

  Future<void> createCommunityPost(String content, String category) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    if (containsObjectionableUgc(trimmed)) {
      throw Exception(
          'Post violates GRIND-X Community Guidelines. Harassment, hate speech, and threats are prohibited.');
    }
    final user = _currentUser ?? UserProfile.offlineGuest();
    final localId = 'post-${DateTime.now().millisecondsSinceEpoch}';
    final localPost = CommunityPostRecord(
      localId: localId,
      authorId: user.id,
      authorName: user.name,
      category: category,
      content: trimmed,
      likesCount: 0,
      createdAt: DateTime.now(),
      pending: true,
    );
    await _db.upsertCommunityPost(localPost);
    _communityPosts = [localPost, ..._communityPosts];
    notifyListeners();

    if (isCloudUser && _isOnline) {
      try {
        await _publishCommunityPost(localId, trimmed, category, user.id);
        await loadCommunityPosts();
      } catch (_) {
        await _db.enqueueSync(
            'post', localId, {'content': trimmed, 'category': category});
      }
    } else if (isCloudUser) {
      await _db.enqueueSync(
          'post', localId, {'content': trimmed, 'category': category});
    }
    _pendingSyncCount = await _db.getSyncQueueCount();
    notifyListeners();
  }

  Future<void> _publishCommunityPost(
      String localId, String content, String category, String owner) async {
    final result = await _api.createPost(content, category);
    final raw = result['post'];
    if (raw is! Map<String, dynamic>) {
      throw StateError('Missing published post.');
    }
    final published = CommunityPostRecord.fromJson(raw, currentUserId: owner);
    await _db.replaceCommunityDraft(localId, published);
  }

  Future<void> deleteCommunityPost(CommunityPostRecord post) async {
    if (post.remoteId case final String id) {
      if (!isCloudUser || !_isOnline) {
        throw Exception('Connect to delete this post.');
      }
      await _api.deletePost(id);
    }
    await _db.deleteCommunityPost(post.localId);
    _communityPosts = await _db.getCommunityPosts();
    notifyListeners();
  }

  // ---- FLUSH SYNC QUEUE & REFRESH FROM CLOUD ----

  // ===========================================================================
  // SAME ACCOUNT, MANY DEVICES
  // ===========================================================================

  /// Pieces of data with no table of their own travel through one small store
  /// on the server. Each item has the time of its last change, and the newest
  /// change wins on every device.
  static const _cloudFeatures = {
    'homeLayout',
    'recipes',
    'stepJourneys',
    WorkoutSounds.key,
    WorkoutSounds.volumeKey,
    GrindHaptics.key,
    motionKey,
  };

  /// Reduce motion: 'system' follows the phone, 'on' or 'off' overrides it.
  static const motionKey = 'reduceMotion';
  String _motionMode = 'system';
  String get motionMode => _motionMode;

  /// True or false when the person overrode the system, else null.
  bool? get reduceMotionOverride => switch (_motionMode) {
        'on' => true,
        'off' => false,
        _ => null,
      };

  bool get workoutHaptics => GrindHaptics.enabled;
  double get workoutVolume => WorkoutSounds.volume;

  void _applyFeedbackPrefs(Map<String, Object?> data) {
    GrindHaptics.enabled = data[GrindHaptics.key] != false;
    final volume = data[WorkoutSounds.volumeKey];
    WorkoutSounds.volume =
        volume is num && volume.isFinite ? volume.toDouble().clamp(0, 1) : 1;
    final motion = data[motionKey];
    _motionMode =
        motion == 'on' || motion == 'off' ? motion as String : 'system';
  }

  /// The parts of the settings that follow the account. Push permission and
  /// background sync belong to each phone.
  static Map<String, dynamic> _settingsForCloud(UserSettingsRecord settings) =>
      settings.toJson()
        ..remove('pushNotifications')
        ..remove('autoSync');

  /// Ids become part of a key, so only plain characters are kept.
  static String _cloudId(String id) {
    final clean = id.replaceAll(RegExp(r'[^A-Za-z0-9_.\-]'), '_');
    return clean.length > 80 ? clean.substring(0, 80) : clean;
  }

  String _cloudStampKey(String owner, String key) => 'cloud_ts:$owner:$key';

  /// Brings this device up to date with the account. Cheap to call often: it
  /// does nothing when a refresh finished a moment ago.
  void catchUpWithAccount({bool force = false}) {
    if (!isCloudUser || !_isOnline || !_initialized) return;
    final last = _lastAccountRefresh;
    if (!force &&
        last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 45)) {
      return;
    }
    unawaited(refreshAndSyncAll());
  }

  /// Deletes on the server, or keeps the request until there is a connection.
  Future<void> _deleteRemote(String type, String localId, String remoteId,
      Future<void> Function() call) async {
    final owner = _currentUser?.id;
    if (_isOnline) {
      try {
        await call();
        return;
      } catch (_) {}
    }
    await _db
        .enqueueSync(type, localId, {'remoteId': remoteId, 'ownerId': owner});
    _pendingSyncCount = await _db.getSyncQueueCount();
    notifyListeners();
  }

  Future<Set<String>> _pendingRemoteDeletes(String type) async {
    final ids = <String>{};
    for (final item in await _db.getSyncQueue()) {
      if (item['entity_type'] != type) continue;
      try {
        final payload = jsonDecode(item['payload_json'] as String) as Map;
        if (payload['remoteId'] != null) ids.add('${payload['remoteId']}');
      } catch (_) {}
    }
    return ids;
  }

  /// Records a change made on this device and sends it to the account.
  Future<void> _cloudSave(String key, Object? value,
      {bool deleted = false, bool deferred = false}) async {
    final user = _currentUser;
    if (user == null || !isCloudUser) return;
    try {
      final stampKey = _cloudStampKey(user.id, key);
      final previous = int.tryParse(await _db.getKV(stampKey) ?? '') ?? 0;
      // Always later than anything this device has seen for the key, even if
      // its clock runs behind another device.
      final now = math.max(DateTime.now().millisecondsSinceEpoch, previous + 1);
      await _db.setKV(stampKey, '$now');
      final payload = <String, dynamic>{
        'ownerId': user.id,
        'key': key,
        'value': deleted ? null : value,
        'deleted': deleted,
        'updatedAt': now,
      };
      await _db.enqueueSync(
          'user_data', key, deferred ? _afterUndoWindow(payload) : payload);
      if (deferred) {
        _cloudFlushTimer?.cancel();
        _cloudFlushTimer = Timer(undoWindow + const Duration(milliseconds: 300),
            () => unawaited(_flushCloud()));
      } else {
        _scheduleCloudFlush();
      }
    } catch (error) {
      debugPrint('Could not queue a synced change: ${error.runtimeType}');
    }
  }

  void _scheduleCloudFlush() {
    _cloudFlushTimer?.cancel();
    _cloudFlushTimer = Timer(
        const Duration(milliseconds: 600), () => unawaited(_flushCloud()));
  }

  /// Sends only the waiting synced changes, without a full refresh.
  Future<void> _flushCloud() async {
    if (_cloudFlushing || !isCloudUser || !_isOnline) return;
    _cloudFlushing = true;
    final owner = _currentUser?.id;
    try {
      for (final item in await _db.getSyncQueue()) {
        if (item['entity_type'] != 'user_data') continue;
        if (_currentUser?.id != owner) return;
        try {
          final payload = Map<String, dynamic>.from(
              jsonDecode(item['payload_json'] as String) as Map);
          if (_waitingForUndo(payload)) {
            // Try again once its Undo window closes.
            _cloudFlushTimer?.cancel();
            _cloudFlushTimer =
                Timer(undoWindow, () => unawaited(_flushCloud()));
            continue;
          }
          if (await _sendCloudItem(payload, owner)) {
            await _db.removeSyncItem(item['id'] as int);
          }
        } catch (_) {}
      }
      _pendingSyncCount = await _db.getSyncQueueCount();
      notifyListeners();
    } finally {
      _cloudFlushing = false;
    }
  }

  /// Returns true when the item is finished (sent, or no longer wanted).
  Future<bool> _sendCloudItem(
      Map<String, dynamic> payload, String? owner) async {
    if (payload['ownerId'] != owner || owner == null) return false;
    final key = payload['key'].toString();
    final reply = await _api.putUserData(
      key,
      value: payload['value'],
      deleted: payload['deleted'] == true,
      updatedAt: (payload['updatedAt'] as num).toInt(),
      device: defaultTargetPlatform.name,
    );
    // Another device had already saved something newer: take that instead.
    if (reply['applied'] == false && reply['item'] is Map) {
      if (await _cloudApplyItem(
          Map<String, dynamic>.from(reply['item'] as Map), owner)) {
        await _loadFromLocalDb();
        _afterCloudApply();
        notifyListeners();
      }
    }
    return true;
  }

  void _scheduleCloudPull() {
    _cloudPullTimer?.cancel();
    _cloudPullTimer = Timer(const Duration(milliseconds: 400),
        () => unawaited(_pullCloudAndReload()));
  }

  Future<void> _pullCloudAndReload() async {
    final owner = _currentUser?.id;
    if (!isCloudUser || !_isOnline || owner == null) return;
    try {
      final changed = await _cloudPull();
      if (changed && owner == _currentUser?.id) {
        await _loadFromLocalDb();
        _afterCloudApply();
        notifyListeners();
      }
    } catch (error) {
      debugPrint('Synced data refresh deferred: ${error.runtimeType}');
    }
  }

  /// Reads what other devices changed. True when something here changed.
  Future<bool> _cloudPull() async {
    final owner = _currentUser?.id;
    if (owner == null || !isCloudUser) return false;
    final sinceKey = 'cloud_since:$owner';
    final since = int.tryParse(await _db.getKV(sinceKey) ?? '') ?? 0;
    final result = await _api.fetchUserData(since: since > 0 ? since - 1 : 0);
    if (owner != _currentUser?.id) return false;
    var changed = false;
    var newest = since;
    for (final item in result.items) {
      final at = (item['updatedAt'] as num?)?.toInt() ?? 0;
      if (at > newest) newest = at;
      if (await _cloudApplyItem(item, owner)) changed = true;
      if (owner != _currentUser?.id) return changed;
    }
    // First time on this device: share what it already holds, so the account
    // has it too. Items the account already has are left alone.
    if (since == 0 && await _db.getKV('cloud_seeded:$owner') == null) {
      await _cloudSeed({for (final item in result.items) '${item['key']}'});
      if (owner != _currentUser?.id) return changed;
      await _db.setKV('cloud_seeded:$owner', '1');
    }
    if (newest > since) await _db.setKV(sinceKey, '$newest');
    return changed;
  }

  Future<void> _cloudSeed(Set<String> onAccount) async {
    Future<void> offer(String key, Object? value) async {
      if (value == null || onAccount.contains(key)) return;
      await _cloudSave(key, value);
    }

    final owner = _currentUser?.id ?? 'device';
    // Only what the person actually set. A new phone's defaults must never
    // reach the account, or they would replace the real choices.
    final mine = _settingsForCloud(_settings);
    if (jsonEncode(mine) !=
        jsonEncode(_settingsForCloud(const UserSettingsRecord()))) {
      await offer('settings', mine);
    }
    if (_favorites.isNotEmpty) {
      await offer('favorite_exercises', _favorites.toList()..sort());
    }
    for (final entry in {
      'plan_calendar': _planCalendarKey,
      'workout_reminders': _workoutReminderKey,
    }.entries) {
      final raw = await _db.getKV(entry.value);
      if (raw != null) await offer(entry.key, jsonDecode(raw));
    }
    final goal = int.tryParse(await _db.getKV('daily_step_goal') ?? '');
    if (goal != null) await offer('step_goal', goal);
    for (final day in (await _db.getHydrationHistory()).take(14)) {
      if (day.amountMl == 0) continue;
      await offer('hydration:${day.dateKey}',
          {'amountMl': day.amountMl, 'targetMl': day.targetMl});
    }
    for (final item in _mealTemplates) {
      await offer('meal_template:${_cloudId(item.localId)}', item.toJson());
    }
    for (final item in _customSplits) {
      await offer('custom_split:${_cloudId(item.localId)}', item.toJson());
    }
    for (final item in _customExercises) {
      await offer('custom_exercise:${_cloudId(item.id)}', item.toJson());
    }
    for (final entry in (await _db.featureData(owner)).entries) {
      if (_cloudFeatures.contains(entry.key)) {
        await offer('feature:${entry.key}', entry.value);
      }
    }
  }

  /// Applies one item from the account if it is newer than what this device
  /// has. True when it changed anything.
  Future<bool> _cloudApplyItem(Map<String, dynamic> item, String owner) async {
    final key = '${item['key']}';
    final at = (item['updatedAt'] as num?)?.toInt() ?? 0;
    final stampKey = _cloudStampKey(owner, key);
    final local = int.tryParse(await _db.getKV(stampKey) ?? '') ?? 0;
    if (at <= local || _currentUser?.id != owner) return false;
    try {
      await _cloudApply(key, item['value'], item['deleted'] == true, owner);
    } catch (error) {
      debugPrint('Skipped a synced item ($key): ${error.runtimeType}');
      return false;
    }
    await _db.setKV(stampKey, '$at');
    _cloudApplied.add(key);
    return true;
  }

  Future<void> _cloudApply(
      String key, Object? value, bool deleted, String owner) async {
    final colon = key.indexOf(':');
    final kind = colon < 0 ? key : key.substring(0, colon);
    final id = colon < 0 ? '' : key.substring(colon + 1);
    Map<String, dynamic> asMap() => Map<String, dynamic>.from(value as Map);
    switch (kind) {
      case 'settings':
        if (deleted) return;
        final incoming = UserSettingsRecord.fromJson(asMap());
        final next = incoming.copyWith(
            pushNotifications: _settings.pushNotifications,
            autoSync: _settings.autoSync);
        await _db.setKV('user_settings', jsonEncode(next.toJson()));
      case 'favorite_exercises':
        await _db.replaceFavorites({
          if (!deleted && value is List)
            for (final name in value) '$name',
        });
      case 'plan_calendar':
        if (!deleted) await _db.setKV(_planCalendarKey, jsonEncode(value));
      case 'workout_reminders':
        if (deleted) return;
        await _db.setKV(_workoutReminderKey, jsonEncode(value));
        try {
          await _fcm.applyWorkoutReminderSchedule(
              WorkoutReminderSchedule.fromJson(asMap()),
              requestPermissions: false);
        } catch (_) {}
      case 'step_goal':
        if (value is num && value >= 1000 && value <= 100000) {
          _dailyStepGoal = value.toInt();
          await _storeStepGoal(_dailyStepGoal);
        }
      case 'hydration_reminders':
        (await SharedPreferences.getInstance())
            .setBool('hydration_reminders', value != false);
      case 'hydration':
        if (deleted) return;
        final day = asMap();
        await _db.upsertHydration(HydrationRecord(
          dateKey: id,
          amountMl: ((day['amountMl'] as num?)?.toInt() ?? 0).clamp(0, 12000),
          targetMl:
              ((day['targetMl'] as num?)?.toInt() ?? 3000).clamp(1000, 8000),
        ));
      case 'meal_template':
        for (final row in await _db.getMealTemplates()) {
          if (_cloudId(row.localId) == id) {
            await _db.deleteMealTemplate(row.localId);
          }
        }
        if (!deleted) {
          await _db.upsertMealTemplate(MealTemplateRecord.fromJson(asMap()));
        }
      case 'custom_split':
        for (final row in await _db.getCustomSplits()) {
          if (_cloudId(row.localId) == id) {
            await _db.deleteCustomSplit(row.localId);
          }
        }
        if (!deleted) {
          await _db.upsertCustomSplit(CustomSplitRecord.fromJson(asMap()));
        }
      case 'custom_exercise':
        final storeKey = _customExercisesKey;
        final raw = await _db.getKV(storeKey);
        final rows = [
          if (raw != null)
            for (final row in jsonDecode(raw) as List)
              Map<String, dynamic>.from(row as Map),
        ]..removeWhere((row) => _cloudId('${row['id']}') == id);
        if (!deleted && value is Map) rows.add(asMap());
        await _db.setKV(storeKey, jsonEncode(rows));
      case 'feature':
        if (_cloudFeatures.contains(id)) {
          await _db.updateFeatureData(owner, id, (_) => deleted ? null : value);
        }
    }
  }

  /// Things that must happen once the new values are loaded.
  void _afterCloudApply() {
    if (_cloudApplied.isEmpty) return;
    final keys = {..._cloudApplied};
    _cloudApplied.clear();
    if (keys.any((key) => key.startsWith('hydration'))) {
      unawaited(syncHydrationReminders(force: true));
    }
    if (keys.contains('plan_calendar')) {
      planCalendarRevision++;
      unawaited(refreshWorkoutWidget());
    }
  }

  Future<void> refreshAndSyncAll() {
    if (!isCloudUser || !_isOnline) return Future.value();
    return _activeSync ??=
        _syncAccount().whenComplete(() => _activeSync = null);
  }

  Future<void> _syncAccount() async {
    final owner = _currentUser?.id;
    _isSyncing = true;
    _syncHadErrors = false;
    notifyListeners();

    try {
      final queue = await _db.getSyncQueue();
      final removingMeals = {
        for (final item in queue)
          if (item['entity_type'] == 'meal_delete') item['local_id'],
      };
      for (final item in queue) {
        if (_currentUser?.id != owner) return;
        final rowId = item['id'] as int;
        final type = item['entity_type'] as String;
        try {
          final payload = Map<String, dynamic>.from(
              jsonDecode(item['payload_json'] as String) as Map);
          // Still inside its Undo window.
          if (_waitingForUndo(payload)) continue;
          switch (type) {
            case 'cardio_delete':
              if (payload['ownerId'] != owner) continue;
              await _api.deleteCardioSession('${payload['remoteId']}');
              break;
            case 'workout':
              final workoutOwner = payload.remove('ownerId');
              if (workoutOwner != null && workoutOwner != owner) continue;
              final response = await _api.createWorkout(payload);
              final rawWorkout = response['workout'];
              if (rawWorkout is Map && rawWorkout['_id'] != null) {
                final localId = item['local_id'] as String;
                final existing =
                    _workouts.where((w) => w.localId == localId).firstOrNull;
                if (existing != null) {
                  await _db.upsertWorkout(existing.copyWith(
                    remoteId: rawWorkout['_id'].toString(),
                    synced: true,
                  ));
                }
              }
              break;
            case 'plan':
              await _api.createPlan(payload);
              break;
            case 'plan_update':
              final id = payload['_id']?.toString();
              if (id != null && id.isNotEmpty) {
                await _api.updatePlan(id, payload);
              }
              break;
            case 'meal_delete':
              final deadline = DateTime.parse(payload['undoUntil'] as String);
              if (deadline.isAfter(DateTime.now())) continue;
              final localId = item['local_id'] as String;
              final remoteId = await _db.mealRemoteId(localId) ??
                  sha256
                      .convert(utf8.encode('$owner:meal:$localId'))
                      .toString()
                      .substring(0, 24);
              if (_currentUser?.id != owner) return;
              await _api.deleteMeal(remoteId);
              if (_currentUser?.id != owner) return;
              await _db.completeMealDeletion(localId);
              continue;
            case 'meal':
              if (removingMeals.contains(item['local_id'])) continue;
              final clientLocalId = item['local_id'] as String;
              final response = await _api
                  .createMeal({...payload, 'clientLocalId': clientLocalId});
              if (_currentUser?.id != owner) return;
              if (response['data'] case final Map raw) {
                await _db.upsertMeal(MealLogRecord.fromJson({
                  ...Map<String, dynamic>.from(raw),
                  'clientLocalId': clientLocalId,
                }));
              } else {
                throw StateError('Meal sync response lacked a record.');
              }
              break;
            case 'body_metric':
              final metricOwner = payload.remove('ownerId');
              if (metricOwner != null && metricOwner != owner) continue;
              await _api.createBodyMetric(payload);
              break;
            case 'cardio_steps':
              if (_uploadingSteps) continue;
              final stepsRes = await _api.upsertDailySteps(payload);
              if (stepsRes == null) {
                throw Exception('Cardio step sync failed');
              }
              break;
            case 'cardio_session':
              final cardioRes = await _api.createCardioSession(payload);
              if (cardioRes?['session'] case final Map raw) {
                if (owner != _currentUser?.id) return;
                final saved = CardioSessionRecord.fromJson(
                    Map<String, dynamic>.from(raw));
                await _db.upsertCardioSession(saved.copyWith(synced: true));
              } else {
                throw StateError('Cardio session sync failed');
              }
              break;
            case 'chat':
              if (payload['senderId'] != _currentUser?.id) continue;
              final created =
                  DateTime.tryParse(payload['createdAt']?.toString() ?? '');
              if (created != null &&
                  !created.isAfter(DateTime.now().subtract(chatRetention))) {
                break;
              }
              final res = await _api.sendChatMessageRest(payload);
              final dataMap = (res['data'] as Map?) ?? {};
              if (dataMap.isNotEmpty) {
                final saved = ChatMessageRecord.fromJson(
                        Map<String, dynamic>.from(dataMap))
                    .copyWith(
                  pending: false,
                  sendStatus: ChatSendStatus.sent,
                  clearError: true,
                );
                await _db.upsertChatMessage(saved);
              }
              break;
            case 'post':
              await _publishCommunityPost(
                  item['local_id'] as String,
                  (payload['content'] ?? '').toString(),
                  (payload['category'] ?? 'General').toString(),
                  _currentUser!.id);
              break;
            case 'onboarding':
              final setupOwner = payload.remove('ownerId');
              if (setupOwner != null && setupOwner != owner) continue;
              if (payload.remove('reset') == true) {
                await _api.resetOnboarding();
              } else {
                await _api.submitOnboarding(payload);
              }
              break;
            case 'profile':
              await _api.updateProfile(payload);
              break;
            case 'profile_picture':
              final img = (payload['profileImage'] ?? '').toString();
              if (img.isNotEmpty) {
                await _api.updateProfilePicture(img);
              }
              break;
            case 'streak_checkin':
              final key = item['local_id'] as String;
              final data = payload.containsKey('dateKey')
                  ? payload
                  : {
                      'dateKey': key,
                      'occurredAt':
                          DateTime.parse(key).toUtc().toIso8601String(),
                      'eventOffsetMinutes':
                          DateTime.parse(key).timeZoneOffset.inMinutes,
                    };
              final result = await _api.checkInStreak(data);
              if (owner != _currentUser?.id) return;
              await _mergeCheckIns(result);
              break;
            case 'review':
              await _api.createReview(
                (payload['exerciseId'] ?? '').toString(),
                (payload['rating'] as num?)?.toInt() ?? 5,
                (payload['comment'] ?? '').toString(),
              );
              break;
            case 'user_data':
              if (!await _sendCloudItem(payload, owner)) continue;
              break;
            case 'workout_delete':
              if (payload['ownerId'] != owner) continue;
              await _api.deleteWorkout('${payload['remoteId']}');
              break;
            case 'plan_delete':
              if (payload['ownerId'] != owner) continue;
              await _api.deletePlan('${payload['remoteId']}');
              break;
            case 'workout_update':
              final updateOwner = payload.remove('ownerId');
              final remoteId = payload.remove('remoteId');
              if (updateOwner != owner || remoteId == null) continue;
              await _api.updateWorkout('$remoteId', payload);
              final sent = (await _db.getWorkouts())
                  .where((w) => w.localId == item['local_id'])
                  .firstOrNull;
              if (sent != null) {
                await _db.upsertWorkout(sent.copyWith(synced: true));
              }
              break;
            case 'fcm_register':
              final tok = (payload['token'] ?? '').toString();
              if (tok.isNotEmpty && _settings.pushNotifications) {
                final ok = await _api.registerFcmToken(
                  token: tok,
                  platform: (payload['platform'] ?? 'unknown').toString(),
                  deviceId: payload['deviceId']?.toString(),
                  deviceName: payload['deviceName']?.toString(),
                  appVersion: payload['appVersion']?.toString(),
                );
                if (!ok) {
                  throw Exception('FCM token sync deferred');
                }
              }
              break;
          }
          if (_currentUser?.id != owner) return;
          await _db.removeSyncItem(rowId);
        } catch (_) {}
      }

      Future<void> safely(Future<void> Function() run) async {
        try {
          await run();
        } catch (error) {
          _syncHadErrors = true;
          debugPrint('Cloud refresh failed: ${error.runtimeType}');
        }
      }

      await Future.wait([
        safely(() async {
          final profileMap = await _api.getProfile();
          if (owner != _currentUser?.id || profileMap.isEmpty) return;
          final refreshed =
              await _keepOnboardingCompletion(UserProfile.fromJson(profileMap));
          if (refreshed.id == owner && owner == _currentUser?.id) {
            _currentUser = refreshed;
            await _persistCurrentUser();
          }
        }),
        safely(() async {
          final targetsMap = await _api.fetchNutritionTargets();
          if (owner != _currentUser?.id) return;
          if (targetsMap.isNotEmpty) {
            _nutritionTargets = NutritionTargets.fromJson(targetsMap);
            await _db.setKV(
                'nutrition_targets', jsonEncode(_nutritionTargets.toJson()));
          }
        }),
        safely(() async {
          final remoteWorkouts = await _api.fetchAllWorkouts();
          if (owner != _currentUser?.id) return;
          final pendingDeletes = await _pendingRemoteDeletes('workout_delete');
          final localRows = await _db.getWorkouts();
          final localById = <String, WorkoutSessionRecord>{};
          for (final workout in localRows) {
            if (workout.ownerId != null && workout.ownerId != owner) continue;
            localById[workout.localId] = workout;
            if (workout.remoteId case final remoteId?) {
              localById[remoteId] = workout;
            }
          }
          final onAccount = <String>{};
          for (final raw in remoteWorkouts) {
            final map = Map<String, dynamic>.from(raw as Map);
            final remote =
                WorkoutSessionRecord.fromJson(map).copyWith(ownerId: owner);
            if (remote.remoteId case final remoteId?) onAccount.add(remoteId);
            if (pendingDeletes.contains(remote.remoteId)) continue;
            final local = localById[map['clientLocalId']?.toString()] ??
                localById[remote.localId] ??
                localById[remote.remoteId];
            // An edit made here that the server has not received yet.
            if (local != null && local.remoteId != null && !local.synced) {
              continue;
            }
            if (owner != _currentUser?.id) return;
            await _db.upsertWorkout(local == null
                ? remote
                : remote.copyWith(
                    localId: local.localId,
                    rating: remote.rating ?? local.rating,
                  ));
          }
          // Deleted on another device.
          for (final row in localRows) {
            if (row.ownerId != null && row.ownerId != owner) continue;
            if (row.remoteId == null || !row.synced) continue;
            if (!onAccount.contains(row.remoteId)) {
              await _db.deleteWorkout(row.localId);
            }
          }
        }),
        safely(() async {
          final remotePrs = await _api.fetchPRs();
          if (owner != _currentUser?.id) return;
          for (final raw in remotePrs) {
            final pr =
                PersonalRecord.fromJson(Map<String, dynamic>.from(raw as Map));
            if (pr.exerciseName.isNotEmpty) await _db.upsertPR(pr);
          }
        }),
        safely(() async {
          final remotePlans = await _api.fetchPlans();
          if (owner != _currentUser?.id) return;
          final pendingDeletes = await _pendingRemoteDeletes('plan_delete');
          final localRows = await _db.getPlans();
          final onAccount = <String>{};
          for (final raw in remotePlans) {
            final remote = WorkoutPlanRecord.fromJson(
                Map<String, dynamic>.from(raw as Map));
            if (remote.remoteId case final remoteId?) onAccount.add(remoteId);
            if (pendingDeletes.contains(remote.remoteId)) continue;
            final local = localRows
                .where((row) =>
                    row.localId == remote.localId ||
                    (remote.remoteId != null &&
                        row.remoteId == remote.remoteId))
                .firstOrNull;
            // An edit made here that the server has not received yet.
            if (local != null && local.remoteId != null && !local.synced) {
              continue;
            }
            if (owner != _currentUser?.id) return;
            await _db.upsertPlan(local == null
                ? remote
                : remote.copyWith(localId: local.localId));
          }
          // Deleted on another device.
          for (final row in localRows) {
            if (row.remoteId == null || !row.synced) continue;
            if (!onAccount.contains(row.remoteId)) {
              await _db.deletePlan(row.localId);
            }
          }
        }),
        safely(() async {
          final remoteMeals = await _api.fetchAllMeals();
          if (owner != _currentUser?.id) return;
          final localRows = await _db.getMeals();
          final localIds = {
            for (final item in localRows)
              if (item.remoteId != null) item.remoteId: item.localId,
          };
          final onAccount = <String>{};
          for (final raw in remoteMeals) {
            if (owner != _currentUser?.id) return;
            final meal = Map<String, dynamic>.from(raw as Map);
            final remoteId = (meal['_id'] ?? meal['id'])?.toString();
            if (remoteId != null) onAccount.add(remoteId);
            final localId = localIds[remoteId];
            await _db.upsertMeal(MealLogRecord.fromJson({
              ...meal,
              if (localId != null) 'clientLocalId': localId,
            }));
          }
          // Deleted on another device.
          for (final row in localRows) {
            if (row.remoteId == null || !row.synced) continue;
            if (!onAccount.contains(row.remoteId)) {
              await _db.deleteMeal(row.localId);
            }
          }
        }),
        safely(() async {
          final remoteMetrics = await _api.fetchAllBodyMetrics();
          if (owner != _currentUser?.id) return;
          await _db.removeDuplicateBodyMetrics();
          final localIds = {
            for (final item in await _db.getBodyMetrics())
              if (item.remoteId != null) item.remoteId: item.localId,
          };
          for (final raw in remoteMetrics) {
            final metric = BodyMetricRecord.fromJson(
                Map<String, dynamic>.from(raw as Map));
            final known = localIds[metric.remoteId];
            await _db.upsertBodyMetric(known == null
                ? metric
                : BodyMetricRecord(
                    localId: known,
                    remoteId: metric.remoteId,
                    weight: metric.weight,
                    bodyFatPercentage: metric.bodyFatPercentage,
                    notes: metric.notes,
                    date: metric.date,
                    synced: true,
                  ));
          }
        }),
        safely(() async {
          await _cloudPull();
        }),
        safely(() async {
          final remoteFavSplits = await _api.fetchFavoriteSplits();
          if (owner != _currentUser?.id) return;
          if (remoteFavSplits.isNotEmpty) {
            _favoriteSplitIds.addAll(remoteFavSplits);
            await _db.setKV(
                'favorite_split_ids', jsonEncode(_favoriteSplitIds.toList()));
          }
        }),
        safely(() async {
          final result = await _api.fetchStreakStatus();
          if (owner == _currentUser?.id) await _mergeCheckIns(result);
        }),
        safely(loadCardioSummary),
      ]);
      if (owner != _currentUser?.id) return;
      await _loadFromLocalDb();
      _afterCloudApply();
      _recomputeOfflineDerivedInsights();
      if (!_syncHadErrors) _lastAccountRefresh = DateTime.now();
      unawaited(_refreshSupplementaryData(owner));
    } catch (error) {
      _syncHadErrors = true;
      debugPrint('Account refresh deferred: ${error.runtimeType}');
    } finally {
      _isSyncing = false;
      _pendingSyncCount = await _db.getSyncQueueCount();
      notifyListeners();
    }
  }

  Future<void> _refreshSupplementaryData(String? owner) async {
    try {
      await Future.wait([
        loadChatRooms(),
        loadCommunityPosts(),
        loadAchievements(),
        loadIntelligence(),
        loadNotificationStatus(),
      ]);
      if (owner != _currentUser?.id) return;
      await loadChatRoomMessages(_activeChatRoom);
      final remoteBlocked = await _api.fetchBlockedUsers();
      if (owner != _currentUser?.id) return;
      _blockedUserIds = remoteBlocked.toSet();
      await _db.setKV('blocked_user_ids', jsonEncode(_blockedUserIds.toList()));
      notifyListeners();
    } catch (error) {
      debugPrint('Supplementary refresh deferred: ${error.runtimeType}');
    }
  }

  Future<void> clearLocalCache() async {
    await resetCardioTimer();
    await _db.clearAllUserData();
    _streakCheckInDates = {};
    await _loadFromLocalDb();
    await _seedStarterPlansIfEmpty();
    _recomputeOfflineDerivedInsights();
    notifyListeners();
  }

  /// Blocks a user immediately in local state/SQLite and syncs when online.
  Future<void> blockUser(String userId) async {
    final trimmed = userId.trim();
    if (trimmed.isEmpty || trimmed == _currentUser?.id) return;
    _blockedUserIds = {..._blockedUserIds, trimmed};
    await _db.setKV('blocked_user_ids', jsonEncode(_blockedUserIds.toList()));
    notifyListeners();

    if (isCloudUser && _isOnline) {
      try {
        final serverList = await _api.blockUser(trimmed);
        _blockedUserIds = serverList.toSet();
        await _db.setKV(
            'blocked_user_ids', jsonEncode(_blockedUserIds.toList()));
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<void> unblockUser(String userId) async {
    final trimmed = userId.trim();
    if (trimmed.isEmpty) return;
    _blockedUserIds = Set<String>.from(_blockedUserIds)..remove(trimmed);
    await _db.setKV('blocked_user_ids', jsonEncode(_blockedUserIds.toList()));
    notifyListeners();

    if (isCloudUser && _isOnline) {
      try {
        final serverList = await _api.unblockUser(trimmed);
        _blockedUserIds = serverList.toSet();
        await _db.setKV(
            'blocked_user_ids', jsonEncode(_blockedUserIds.toList()));
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<void> reportCommunityContent({
    required String targetType,
    required String targetId,
    String? targetUserId,
    required String reason,
    String details = '',
  }) async {
    if (isCloudUser && _isOnline) {
      await _api.reportModerationContent(
        targetType: targetType,
        targetId: targetId,
        targetUserId: targetUserId,
        reason: reason,
        details: details,
      );
    }
  }

  /// Permanently deletes the authenticated Cloud account and wipes all device data.
  Future<void> deleteCloudAccount(String password) async {
    if (!isCloudUser) {
      await deleteLocalGuestData();
      return;
    }
    if (!_isOnline) {
      throw Exception(
          'Internet connection is required to delete your account.');
    }
    await _api.deleteAccount(password);
    try {
      await _unregisterFcmTokenBeforeAuthClear();
    } catch (_) {}
    await _wipeAllLocalAccountState();
  }

  /// Wipes local guest profile and all offline SQLite/SharedPreferences records.
  Future<void> deleteLocalGuestData() async {
    await _wipeAllLocalAccountState();
  }

  Future<void> _wipeAllLocalAccountState() async {
    await _fcm.updateRestAlert(null, owner: liveWorkout);
    liveWorkout.clear();
    await _strengthDraftWrites;
    await _mealLogWrites;
    final deletedNutritionKey =
        'nutrition_feedback_${_currentUser?.id ?? 'device'}';
    final deletedDraftKey = _strengthDraftKey;
    final deletedOwner = _currentUser?.id ?? 'device';
    await GymArrival(deletedOwner).deleteAccountData();
    try {
      await _fcm.applyWorkoutReminderSchedule(const WorkoutReminderSchedule());
    } catch (_) {}
    await resetCardioTimer();
    _socket.disconnect();
    _token = null;
    _currentUser = null;
    await refreshWorkoutWidget();
    _blockedUserIds = {};
    _registeredDevicesCount = 0;
    _backendFcmConfigured = null;
    _pendingNotificationRoute = null;
    _api.setToken(null);
    await _notificationWrites;
    await _db.deleteFeatureData(deletedOwner);
    await _db.clearAllUserData();
    await _db.setKV(deletedDraftKey, 'null');
    await _db.setKV(deletedNutritionKey, '');
    await _db.setKV('nutrition_targets', 'null');
    _nutritionTargets = const NutritionTargets();
    if (_protectCapsuleAudio) {
      await WorkoutPlatform.invoke<void>('clearCapsuleKey');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('auth_user');
    await prefs.remove('workout_seen_tips');
    await prefs.remove('workout_ghost_lifter');
    await prefs.remove('workout_rest_cue');
    _seenWorkoutTips.clear();
    _ghostLifter = true;
    _restCue = RestCue.tone;
    _streakCheckInDates = {};
    await _loadFromLocalDb();
    _recomputeOfflineDerivedInsights();
    notifyListeners();
  }

  @override
  void dispose() {
    _homeWidgetTimer?.cancel();
    liveWorkout.dispose();
    _chatExpiryTimer?.cancel();
    _stepFlushTimer?.cancel();
    _socketSyncTimer?.cancel();
    _cloudFlushTimer?.cancel();
    _cloudPullTimer?.cancel();
    _syncWatchdog?.cancel();
    _dayRolloverTimer?.cancel();
    _stepUploadTimer?.cancel();
    _connSub?.cancel();
    _cardioTicker?.cancel();
    _socket.disconnect();
    unawaited(_steps.dispose());
    unawaited(_gps.dispose());
    unawaited(_fcm.dispose());
    super.dispose();
  }
}
