import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/app_models.dart';

class LocalDb {
  LocalDb._();
  static final LocalDb instance = LocalDb._();

  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    final path = p.join(dir, 'grindx_offline_v1.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE kv_store (
            k TEXT PRIMARY KEY,
            v TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE workouts (
            local_id TEXT PRIMARY KEY,
            remote_id TEXT,
            title TEXT NOT NULL,
            category TEXT NOT NULL,
            muscle TEXT NOT NULL,
            duration_minutes INTEGER NOT NULL,
            calories INTEGER NOT NULL,
            total_volume REAL NOT NULL,
            exercises_json TEXT NOT NULL,
            completed_at TEXT NOT NULL,
            synced INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE plans (
            local_id TEXT PRIMARY KEY,
            remote_id TEXT,
            name TEXT NOT NULL,
            description TEXT NOT NULL,
            category TEXT NOT NULL,
            exercises_json TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            synced INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE meals (
            local_id TEXT PRIMARY KEY,
            remote_id TEXT,
            name TEXT NOT NULL,
            calories REAL NOT NULL,
            protein REAL NOT NULL,
            carbs REAL NOT NULL,
            fat REAL NOT NULL,
            meal_type TEXT NOT NULL,
            consumed_at TEXT NOT NULL,
            synced INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE body_metrics (
            local_id TEXT PRIMARY KEY,
            remote_id TEXT,
            weight REAL NOT NULL,
            body_fat REAL,
            notes TEXT NOT NULL,
            recorded_at TEXT NOT NULL,
            synced INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE personal_records (
            exercise_name TEXT PRIMARY KEY,
            max_weight REAL NOT NULL,
            max_reps INTEGER NOT NULL,
            achieved_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE favorites (
            exercise_name TEXT PRIMARY KEY
          )
        ''');
        await db.execute('''
          CREATE TABLE chat_messages (
            local_id TEXT PRIMARY KEY,
            remote_id TEXT,
            room TEXT NOT NULL,
            sender_id TEXT NOT NULL,
            sender_name TEXT NOT NULL,
            message TEXT NOT NULL,
            message_type TEXT NOT NULL DEFAULT 'text',
            created_at TEXT NOT NULL,
            pending INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE community_posts (
            local_id TEXT PRIMARY KEY,
            remote_id TEXT,
            author_name TEXT NOT NULL,
            category TEXT NOT NULL,
            content TEXT NOT NULL,
            likes_count INTEGER NOT NULL DEFAULT 0,
            liked_by_me INTEGER NOT NULL DEFAULT 0,
            comments_json TEXT NOT NULL DEFAULT '[]',
            created_at TEXT NOT NULL,
            pending INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE sync_queue (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            entity_type TEXT NOT NULL,
            local_id TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  Future<void> setKV(String key, String value) async {
    final d = await db;
    await d.insert('kv_store', {'k': key, 'v': value}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getKV(String key) async {
    final d = await db;
    final rows = await d.query('kv_store', where: 'k = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['v'] as String?;
  }

  // ---- WORKOUTS ----
  Future<List<WorkoutSessionRecord>> getWorkouts() async {
    final d = await db;
    final rows = await d.query('workouts', orderBy: 'completed_at DESC');
    return rows.map((r) {
      final exRaw = jsonDecode(r['exercises_json'] as String) as List;
      return WorkoutSessionRecord(
        localId: r['local_id'] as String,
        remoteId: r['remote_id'] as String?,
        title: r['title'] as String,
        category: r['category'] as String,
        muscle: r['muscle'] as String,
        durationMinutes: r['duration_minutes'] as int,
        calories: r['calories'] as int,
        totalVolume: (r['total_volume'] as num).toDouble(),
        exercises: exRaw
            .map((e) => WorkoutExerciseLog.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        completedAt: DateTime.tryParse(r['completed_at'] as String) ?? DateTime.now(),
        synced: (r['synced'] as int) == 1,
      );
    }).toList();
  }

  Future<void> upsertWorkout(WorkoutSessionRecord w) async {
    final d = await db;
    await d.insert(
      'workouts',
      {
        'local_id': w.localId,
        'remote_id': w.remoteId,
        'title': w.title,
        'category': w.category,
        'muscle': w.muscle,
        'duration_minutes': w.durationMinutes,
        'calories': w.calories,
        'total_volume': w.totalVolume,
        'exercises_json': jsonEncode(w.exercises.map((e) => e.toJson()).toList()),
        'completed_at': w.completedAt.toIso8601String(),
        'synced': w.synced ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteWorkout(String localId) async {
    final d = await db;
    await d.delete('workouts', where: 'local_id = ?', whereArgs: [localId]);
  }

  // ---- PLANS ----
  Future<List<WorkoutPlanRecord>> getPlans() async {
    final d = await db;
    final rows = await d.query('plans', orderBy: 'updated_at DESC');
    return rows.map((r) {
      final exRaw = jsonDecode(r['exercises_json'] as String) as List;
      return WorkoutPlanRecord(
        localId: r['local_id'] as String,
        remoteId: r['remote_id'] as String?,
        name: r['name'] as String,
        description: r['description'] as String,
        category: r['category'] as String,
        exercises: exRaw
            .map((e) => PlanExerciseItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        updatedAt: DateTime.tryParse(r['updated_at'] as String) ?? DateTime.now(),
        synced: (r['synced'] as int) == 1,
      );
    }).toList();
  }

  Future<void> upsertPlan(WorkoutPlanRecord plan) async {
    final d = await db;
    await d.insert(
      'plans',
      {
        'local_id': plan.localId,
        'remote_id': plan.remoteId,
        'name': plan.name,
        'description': plan.description,
        'category': plan.category,
        'exercises_json': jsonEncode(plan.exercises.map((e) => e.toJson()).toList()),
        'updated_at': plan.updatedAt.toIso8601String(),
        'synced': plan.synced ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deletePlan(String localId) async {
    final d = await db;
    await d.delete('plans', where: 'local_id = ?', whereArgs: [localId]);
  }

  // ---- MEALS ----
  Future<List<MealLogRecord>> getMeals() async {
    final d = await db;
    final rows = await d.query('meals', orderBy: 'consumed_at DESC');
    return rows
        .map((r) => MealLogRecord(
              localId: r['local_id'] as String,
              remoteId: r['remote_id'] as String?,
              name: r['name'] as String,
              calories: (r['calories'] as num).toDouble(),
              protein: (r['protein'] as num).toDouble(),
              carbs: (r['carbs'] as num).toDouble(),
              fat: (r['fat'] as num).toDouble(),
              mealType: r['meal_type'] as String,
              consumedAt: DateTime.tryParse(r['consumed_at'] as String) ?? DateTime.now(),
              synced: (r['synced'] as int) == 1,
            ))
        .toList();
  }

  Future<void> upsertMeal(MealLogRecord meal) async {
    final d = await db;
    await d.insert(
      'meals',
      {
        'local_id': meal.localId,
        'remote_id': meal.remoteId,
        'name': meal.name,
        'calories': meal.calories,
        'protein': meal.protein,
        'carbs': meal.carbs,
        'fat': meal.fat,
        'meal_type': meal.mealType,
        'consumed_at': meal.consumedAt.toIso8601String(),
        'synced': meal.synced ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteMeal(String localId) async {
    final d = await db;
    await d.delete('meals', where: 'local_id = ?', whereArgs: [localId]);
  }

  // ---- BODY METRICS ----
  Future<List<BodyMetricRecord>> getBodyMetrics() async {
    final d = await db;
    final rows = await d.query('body_metrics', orderBy: 'recorded_at DESC');
    return rows
        .map((r) => BodyMetricRecord(
              localId: r['local_id'] as String,
              remoteId: r['remote_id'] as String?,
              weight: (r['weight'] as num).toDouble(),
              bodyFatPercentage: (r['body_fat'] as num?)?.toDouble(),
              notes: r['notes'] as String,
              date: DateTime.tryParse(r['recorded_at'] as String) ?? DateTime.now(),
              synced: (r['synced'] as int) == 1,
            ))
        .toList();
  }

  Future<void> upsertBodyMetric(BodyMetricRecord m) async {
    final d = await db;
    await d.insert(
      'body_metrics',
      {
        'local_id': m.localId,
        'remote_id': m.remoteId,
        'weight': m.weight,
        'body_fat': m.bodyFatPercentage,
        'notes': m.notes,
        'recorded_at': m.date.toIso8601String(),
        'synced': m.synced ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- PRs & FAVORITES ----
  Future<Map<String, PersonalRecord>> getPersonalRecords() async {
    final d = await db;
    final rows = await d.query('personal_records');
    final map = <String, PersonalRecord>{};
    for (final r in rows) {
      final pr = PersonalRecord(
        exerciseName: r['exercise_name'] as String,
        maxWeight: (r['max_weight'] as num).toDouble(),
        maxReps: r['max_reps'] as int,
        achievedAt: DateTime.tryParse(r['achieved_at'] as String) ?? DateTime.now(),
      );
      map[pr.exerciseName] = pr;
    }
    return map;
  }

  Future<void> upsertPR(PersonalRecord pr) async {
    final d = await db;
    await d.insert(
      'personal_records',
      {
        'exercise_name': pr.exerciseName,
        'max_weight': pr.maxWeight,
        'max_reps': pr.maxReps,
        'achieved_at': pr.achievedAt.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Set<String>> getFavorites() async {
    final d = await db;
    final rows = await d.query('favorites');
    return rows.map((r) => r['exercise_name'] as String).toSet();
  }

  Future<void> setFavorite(String exerciseName, bool fav) async {
    final d = await db;
    if (fav) {
      await d.insert('favorites', {'exercise_name': exerciseName},
          conflictAlgorithm: ConflictAlgorithm.ignore);
    } else {
      await d.delete('favorites', where: 'exercise_name = ?', whereArgs: [exerciseName]);
    }
  }

  // ---- CHAT MESSAGES ----
  Future<List<ChatMessageRecord>> getChatMessages(String room) async {
    final d = await db;
    final rows = await d.query(
      'chat_messages',
      where: 'room = ?',
      whereArgs: [room],
      orderBy: 'created_at ASC',
      limit: 120,
    );
    return rows
        .map((r) => ChatMessageRecord(
              localId: r['local_id'] as String,
              remoteId: r['remote_id'] as String?,
              room: r['room'] as String,
              senderId: r['sender_id'] as String,
              senderName: r['sender_name'] as String,
              message: r['message'] as String,
              messageType: r['message_type'] as String,
              createdAt: DateTime.tryParse(r['created_at'] as String) ?? DateTime.now(),
              pending: (r['pending'] as int) == 1,
            ))
        .toList();
  }

  Future<void> upsertChatMessage(ChatMessageRecord msg) async {
    final d = await db;
    await d.insert(
      'chat_messages',
      {
        'local_id': msg.localId,
        'remote_id': msg.remoteId,
        'room': msg.room,
        'sender_id': msg.senderId,
        'sender_name': msg.senderName,
        'message': msg.message,
        'message_type': msg.messageType,
        'created_at': msg.createdAt.toIso8601String(),
        'pending': msg.pending ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- COMMUNITY POSTS ----
  Future<List<CommunityPostRecord>> getCommunityPosts() async {
    final d = await db;
    final rows = await d.query('community_posts', orderBy: 'created_at DESC', limit: 60);
    return rows.map((r) {
      final rawComments = jsonDecode(r['comments_json'] as String) as List;
      return CommunityPostRecord(
        localId: r['local_id'] as String,
        remoteId: r['remote_id'] as String?,
        authorName: r['author_name'] as String,
        category: r['category'] as String,
        content: r['content'] as String,
        likesCount: r['likes_count'] as int,
        likedByMe: (r['liked_by_me'] as int) == 1,
        comments: rawComments
            .map((c) => CommunityCommentRecord.fromJson(Map<String, dynamic>.from(c as Map)))
            .toList(),
        createdAt: DateTime.tryParse(r['created_at'] as String) ?? DateTime.now(),
        pending: (r['pending'] as int) == 1,
      );
    }).toList();
  }

  Future<void> upsertCommunityPost(CommunityPostRecord post) async {
    final d = await db;
    await d.insert(
      'community_posts',
      {
        'local_id': post.localId,
        'remote_id': post.remoteId,
        'author_name': post.authorName,
        'category': post.category,
        'content': post.content,
        'likes_count': post.likesCount,
        'liked_by_me': post.likedByMe ? 1 : 0,
        'comments_json': jsonEncode(post.comments
            .map((c) => {
                  '_id': c.id,
                  'authorName': c.authorName,
                  'content': c.content,
                  'createdAt': c.createdAt.toIso8601String(),
                })
            .toList()),
        'created_at': post.createdAt.toIso8601String(),
        'pending': post.pending ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- SYNC QUEUE ----
  Future<void> enqueueSync(String entityType, String localId, Map<String, dynamic> payload) async {
    final d = await db;
    await d.insert('sync_queue', {
      'entity_type': entityType,
      'local_id': localId,
      'payload_json': jsonEncode(payload),
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getSyncQueue() async {
    final d = await db;
    return d.query('sync_queue', orderBy: 'id ASC');
  }

  Future<int> getSyncQueueCount() async {
    final d = await db;
    final res = await d.rawQuery('SELECT COUNT(*) AS c FROM sync_queue');
    return Sqflite.firstIntValue(res) ?? 0;
  }

  Future<void> removeSyncItem(int id) async {
    final d = await db;
    await d.delete('sync_queue', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearAllUserData() async {
    final d = await db;
    for (final table in [
      'workouts',
      'plans',
      'meals',
      'body_metrics',
      'personal_records',
      'favorites',
      'chat_messages',
      'community_posts',
      'sync_queue',
    ]) {
      await d.delete(table);
    }
  }
}
