import 'dart:convert';
import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/app_models.dart';
import '../models/pr_capsule.dart';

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
      version: 11,
      onCreate: (db, version) async {
        await _createV1Tables(db);
        await _createV2Tables(db);
        await _createV3Tables(db);
        await _createV4Tables(db);
        await db.execute('ALTER TABLE workouts ADD COLUMN rating INTEGER');
        await _addStepHours(db);
        await _addCardioStartedAt(db);
        await _createPrCapsules(db);
        await _createFeatureData(db);
        await _createWorkoutOwners(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createV2Tables(db);
        }
        if (oldVersion < 3) {
          await _createV3Tables(db);
        }
        if (oldVersion < 4) {
          await _createV4Tables(db);
        }
        if (oldVersion >= 3 && oldVersion < 5) {
          await db.execute(
              'ALTER TABLE cardio_sessions ADD COLUMN duration_seconds INTEGER');
        }
        if (oldVersion < 6) {
          await db.execute('ALTER TABLE workouts ADD COLUMN rating INTEGER');
        }
        if (oldVersion < 7) await _addStepHours(db);
        if (oldVersion < 8) await _addCardioStartedAt(db);
        if (oldVersion < 9) await _createPrCapsules(db);
        if (oldVersion < 10) await _createFeatureData(db);
        if (oldVersion < 11) await _createWorkoutOwners(db);
      },
    );
    return _db!;
  }

  Future<void> _createFeatureData(Database db) => db.execute("""
    CREATE TABLE feature_data (
      owner TEXT NOT NULL,
      feature TEXT NOT NULL,
      payload TEXT NOT NULL,
      PRIMARY KEY (owner, feature)
    )
  """);

  Future<void> _createWorkoutOwners(Database db) => db.execute("""
    CREATE TABLE workout_owners (
      local_id TEXT PRIMARY KEY,
      owner TEXT NOT NULL
    )
  """);

  Future<Map<String, Object?>> featureData(String owner) async {
    final database = await db;
    final rows = await database.query('feature_data',
        where: 'owner = ?', whereArgs: [owner], orderBy: 'feature');
    return {
      for (final row in rows)
        row['feature'] as String: jsonDecode(row['payload'] as String),
    };
  }

  Future<Object?> updateFeatureData(
    String owner,
    String feature,
    Object? Function(Object? current) update,
  ) async {
    final database = await db;
    return database.transaction((transaction) async {
      final rows = await transaction.query('feature_data',
          columns: ['payload'],
          where: 'owner = ? AND feature = ?',
          whereArgs: [owner, feature]);
      final value = update(
          rows.isEmpty ? null : jsonDecode(rows.single['payload'] as String));
      if (value == null) {
        await transaction.delete('feature_data',
            where: 'owner = ? AND feature = ?', whereArgs: [owner, feature]);
      } else {
        await transaction.insert(
          'feature_data',
          {'owner': owner, 'feature': feature, 'payload': jsonEncode(value)},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      return value;
    });
  }

  Future<void> deleteFeatureData(String owner) async {
    final database = await db;
    await database
        .delete('feature_data', where: 'owner = ?', whereArgs: [owner]);
  }

  Future<void> _createPrCapsules(Database db) => db.execute('''
    CREATE TABLE pr_capsules (
      id TEXT PRIMARY KEY,
      owner TEXT NOT NULL,
      exercise TEXT NOT NULL,
      exercise_key TEXT NOT NULL,
      target_kg REAL NOT NULL,
      audio BLOB NOT NULL,
      unlocked INTEGER NOT NULL DEFAULT 0,
      revealed INTEGER NOT NULL DEFAULT 0
    )
  ''');

  Future<List<PrCapsule>> prCapsules(String owner) async {
    final database = await db;
    final rows = await database.query('pr_capsules',
        columns: ['id', 'exercise', 'target_kg', 'unlocked', 'revealed'],
        where: 'owner = ?',
        whereArgs: [owner],
        orderBy: 'id DESC');
    return rows.map(PrCapsule.fromRow).toList();
  }

  Future<void> addPrCapsule(
      String owner, PrCapsule capsule, Uint8List audio) async {
    final database = await db;
    await database.insert('pr_capsules', {
      'id': capsule.id,
      'owner': owner,
      'exercise': capsule.exercise,
      'exercise_key': capsule.exercise.trim().toLowerCase(),
      'target_kg': capsule.targetKg,
      'audio': audio,
    });
  }

  Future<List<PrCapsule>> saveWorkoutAndUnlockCapsules(
      String owner, WorkoutSessionRecord session) async {
    final database = await db;
    return database.transaction((transaction) async {
      await _writeWorkout(transaction, session.copyWith(ownerId: owner));
      final unlocked = <PrCapsule>[];
      for (final log in session.exercises) {
        var bestWeight = 0.0;
        for (final set in log.sets) {
          if (set.completed &&
              set.setType != 'warmup' &&
              set.reps > 0 &&
              set.weight > bestWeight) {
            bestWeight = set.weight;
          }
        }
        if (bestWeight == 0) continue;
        const eligible =
            'owner = ? AND exercise_key = ? AND unlocked = 0 AND target_kg <= ?';
        final args = [owner, log.exerciseName.trim().toLowerCase(), bestWeight];
        final matches = await transaction.query(
          'pr_capsules',
          columns: ['id', 'exercise', 'target_kg'],
          where: eligible,
          whereArgs: args,
          orderBy: 'id',
        );
        if (matches.isEmpty) continue;
        await transaction.update('pr_capsules', {'unlocked': 1},
            where: eligible, whereArgs: args);
        unlocked.addAll(
            matches.map((row) => PrCapsule.fromRow({...row, 'unlocked': 1})));
      }
      return unlocked;
    });
  }

  Future<bool> revealPrCapsule(String owner, String id) async {
    final database = await db;
    return await database.update('pr_capsules', {'revealed': 1},
            where: 'owner = ? AND id = ? AND unlocked = 1 AND revealed = 0',
            whereArgs: [owner, id]) ==
        1;
  }

  Future<Uint8List?> prCapsuleAudio(String owner, String id) async {
    final database = await db;
    final rows = await database.query('pr_capsules',
        columns: ['audio'],
        where: 'owner = ? AND id = ? AND unlocked = 1',
        whereArgs: [owner, id]);
    return rows.firstOrNull?['audio'] as Uint8List?;
  }

  Future<void> deletePrCapsule(String owner, String id) async {
    final database = await db;
    await database.delete('pr_capsules',
        where: 'owner = ? AND id = ?', whereArgs: [owner, id]);
  }

  Future<void> _addCardioStartedAt(Database db) =>
      db.execute('ALTER TABLE cardio_sessions ADD COLUMN started_at TEXT');

  Future<void> _addStepHours(Database db) => db.execute(
      "ALTER TABLE daily_steps ADD COLUMN hourly_steps_json TEXT NOT NULL DEFAULT '{}'");

  Future<void> _createV1Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS kv_store (
        k TEXT PRIMARY KEY,
        v TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS workouts (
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
      CREATE TABLE IF NOT EXISTS plans (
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
      CREATE TABLE IF NOT EXISTS meals (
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
      CREATE TABLE IF NOT EXISTS body_metrics (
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
      CREATE TABLE IF NOT EXISTS personal_records (
        exercise_name TEXT PRIMARY KEY,
        max_weight REAL NOT NULL,
        max_reps INTEGER NOT NULL,
        achieved_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS favorites (
        exercise_name TEXT PRIMARY KEY
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS chat_messages (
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
      CREATE TABLE IF NOT EXISTS community_posts (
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
      CREATE TABLE IF NOT EXISTS sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_type TEXT NOT NULL,
        local_id TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createV2Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS custom_splits (
        local_id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT NOT NULL,
        category TEXT NOT NULL,
        schedule_json TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS hydration_logs (
        date_key TEXT PRIMARY KEY,
        amount_ml INTEGER NOT NULL DEFAULT 0,
        target_ml INTEGER NOT NULL DEFAULT 3000
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS meal_templates (
        local_id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        meal_type TEXT NOT NULL,
        calories REAL NOT NULL,
        protein REAL NOT NULL,
        carbs REAL NOT NULL,
        fat REAL NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS exercise_reviews (
        local_id TEXT PRIMARY KEY,
        remote_id TEXT,
        exercise_id TEXT NOT NULL,
        author TEXT NOT NULL,
        rating INTEGER NOT NULL,
        comment TEXT NOT NULL,
        helpful INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        pending INTEGER NOT NULL DEFAULT 0
      )
    ''');
    try {
      await db.execute(
          "ALTER TABLE workouts ADD COLUMN notes TEXT NOT NULL DEFAULT ''");
    } catch (_) {}
    try {
      await db.execute(
          'ALTER TABLE workouts ADD COLUMN is_public INTEGER NOT NULL DEFAULT 0');
    } catch (_) {}
    try {
      await db.execute(
          "ALTER TABLE community_posts ADD COLUMN author_id TEXT NOT NULL DEFAULT ''");
    } catch (_) {}
  }

  Future<void> _createV3Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS daily_steps (
        date_key TEXT PRIMARY KEY,
        measured_steps INTEGER NOT NULL DEFAULT 0,
        manual_steps INTEGER NOT NULL DEFAULT 0,
        goal_steps INTEGER NOT NULL DEFAULT 8000,
        distance_km REAL NOT NULL DEFAULT 0,
        calories_burned INTEGER NOT NULL DEFAULT 0,
        active_minutes INTEGER NOT NULL DEFAULT 0,
        source TEXT NOT NULL DEFAULT 'device_sensor',
        updated_at TEXT NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS cardio_sessions (
        local_id TEXT PRIMARY KEY,
        remote_id TEXT,
        activity_type TEXT NOT NULL,
        title TEXT NOT NULL,
        duration_minutes INTEGER NOT NULL,
        duration_seconds INTEGER,
        distance_km REAL NOT NULL DEFAULT 0,
        calories INTEGER NOT NULL DEFAULT 0,
        avg_heart_rate INTEGER,
        steps INTEGER NOT NULL DEFAULT 0,
        intensity TEXT NOT NULL DEFAULT 'Moderate',
        source TEXT NOT NULL DEFAULT 'manual',
        notes TEXT NOT NULL DEFAULT '',
        completed_at TEXT NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )
    ''');
    try {
      await db.execute(
          "ALTER TABLE chat_messages ADD COLUMN send_status TEXT NOT NULL DEFAULT 'sent'");
    } catch (_) {}
    try {
      await db
          .execute('ALTER TABLE chat_messages ADD COLUMN error_message TEXT');
    } catch (_) {}
  }

  Future<void> _createV4Tables(Database db) async {
    try {
      await db.execute(
          "ALTER TABLE cardio_sessions ADD COLUMN distance_source TEXT NOT NULL DEFAULT 'none'");
    } catch (_) {}
    try {
      await db.execute(
          "ALTER TABLE cardio_sessions ADD COLUMN route_points_json TEXT NOT NULL DEFAULT '[]'");
    } catch (_) {}
  }

  Future<void> setKV(String key, String value) async {
    final d = await db;
    await d.insert('kv_store', {'k': key, 'v': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getKV(String key) async {
    final d = await db;
    final rows =
        await d.query('kv_store', where: 'k = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['v'] as String?;
  }

  // ---- WORKOUTS ----
  Future<List<WorkoutSessionRecord>> getWorkouts() async {
    final d = await db;
    final rows = await d.rawQuery('''
      SELECT workouts.*, workout_owners.owner AS owner_id
      FROM workouts LEFT JOIN workout_owners USING (local_id)
      ORDER BY completed_at DESC
    ''');
    return rows.map((r) {
      final exRaw = jsonDecode(r['exercises_json'] as String) as List;
      return WorkoutSessionRecord(
        localId: r['local_id'] as String,
        remoteId: r['remote_id'] as String?,
        ownerId: r['owner_id'] as String?,
        title: r['title'] as String,
        category: r['category'] as String,
        muscle: r['muscle'] as String,
        durationMinutes: r['duration_minutes'] as int,
        calories: r['calories'] as int,
        totalVolume: (r['total_volume'] as num).toDouble(),
        exercises: exRaw
            .map((e) => WorkoutExerciseLog.fromJson(
                Map<String, dynamic>.from(e as Map)))
            .toList(),
        completedAt:
            DateTime.tryParse(r['completed_at'] as String) ?? DateTime.now(),
        synced: (r['synced'] as int) == 1,
        isPublic: (r['is_public'] as int? ?? 0) == 1,
        notes: (r['notes'] as String?) ?? '',
        rating: r['rating'] as int?,
      );
    }).toList();
  }

  Future<void> upsertWorkout(WorkoutSessionRecord w) async =>
      (await db).transaction((transaction) => _writeWorkout(transaction, w));

  Future<void> _writeWorkout(
      DatabaseExecutor executor, WorkoutSessionRecord w) async {
    if (w.ownerId case final owner?) {
      await executor.insert(
        'workout_owners',
        {'local_id': w.localId, 'owner': owner},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await executor.insert(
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
        'exercises_json':
            jsonEncode(w.exercises.map((e) => e.toJson()).toList()),
        'completed_at': w.completedAt.toIso8601String(),
        'synced': w.synced ? 1 : 0,
        'is_public': w.isPublic ? 1 : 0,
        'notes': w.notes,
        'rating': w.rating,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteWorkout(String localId) async {
    final d = await db;
    await d.transaction((transaction) async {
      await transaction
          .delete('workouts', where: 'local_id = ?', whereArgs: [localId]);
      await transaction.delete('workout_owners',
          where: 'local_id = ?', whereArgs: [localId]);
    });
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
            .map((e) =>
                PlanExerciseItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        updatedAt:
            DateTime.tryParse(r['updated_at'] as String) ?? DateTime.now(),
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
        'exercises_json':
            jsonEncode(plan.exercises.map((e) => e.toJson()).toList()),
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

  // ---- CUSTOM SPLITS ----
  Future<List<CustomSplitRecord>> getCustomSplits() async {
    final d = await db;
    final rows = await d.query('custom_splits', orderBy: 'updated_at DESC');
    return rows.map((r) {
      final schedRaw = jsonDecode(r['schedule_json'] as String) as List;
      return CustomSplitRecord(
        localId: r['local_id'] as String,
        name: r['name'] as String,
        description: r['description'] as String,
        category: r['category'] as String,
        schedule: schedRaw
            .map((e) => CustomSplitDaySchedule.fromJson(
                Map<String, dynamic>.from(e as Map)))
            .toList(),
        updatedAt:
            DateTime.tryParse(r['updated_at'] as String) ?? DateTime.now(),
      );
    }).toList();
  }

  Future<void> upsertCustomSplit(CustomSplitRecord split) async {
    final d = await db;
    await d.insert(
      'custom_splits',
      {
        'local_id': split.localId,
        'name': split.name,
        'description': split.description,
        'category': split.category,
        'schedule_json':
            jsonEncode(split.schedule.map((s) => s.toJson()).toList()),
        'updated_at': split.updatedAt.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteCustomSplit(String localId) async {
    final d = await db;
    await d
        .delete('custom_splits', where: 'local_id = ?', whereArgs: [localId]);
  }

  // ---- MEALS & TEMPLATES & HYDRATION ----
  Future<List<MealLogRecord>> getMeals() async {
    final d = await db;
    final rows = await d.query(
      'meals',
      where:
          "local_id NOT IN (SELECT local_id FROM sync_queue WHERE entity_type = 'meal_delete')",
      orderBy: 'consumed_at DESC',
    );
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
              consumedAt: DateTime.tryParse(r['consumed_at'] as String) ??
                  DateTime.now(),
              synced: (r['synced'] as int) == 1,
            ))
        .toList();
  }

  Future<void> upsertMeal(MealLogRecord meal,
      {bool queueForSync = false}) async {
    final d = await db;
    Future<void> persist(DatabaseExecutor executor) => executor
        .insert(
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
        )
        .then((_) {});
    if (!queueForSync) {
      await persist(d);
      return;
    }
    await d.transaction((txn) async {
      await persist(txn);
      await txn.delete('sync_queue',
          where: "entity_type = 'meal' AND local_id = ?",
          whereArgs: [meal.localId]);
      await txn.insert('sync_queue', {
        'entity_type': 'meal',
        'local_id': meal.localId,
        'payload_json': jsonEncode(meal.toApiPayload()),
        'created_at': DateTime.now().toIso8601String(),
      });
    });
  }

  Future<void> deleteMeal(String localId) async {
    final d = await db;
    await d.delete('meals', where: 'local_id = ?', whereArgs: [localId]);
  }

  Future<void> queueMealDeletion(String localId, DateTime undoUntil) async {
    final d = await db;
    await d.transaction((txn) async {
      final pending = await txn.query('sync_queue',
          where: "entity_type = 'meal_delete' AND local_id = ?",
          whereArgs: [localId],
          limit: 1);
      if (pending.isNotEmpty) return;
      await txn.insert('sync_queue', {
        'entity_type': 'meal_delete',
        'local_id': localId,
        'payload_json':
            jsonEncode({'undoUntil': undoUntil.toUtc().toIso8601String()}),
        'created_at': DateTime.now().toIso8601String(),
      });
    });
  }

  Future<bool> undoMealDeletion(String localId) async {
    final d = await db;
    return d.transaction((txn) async {
      final rows = await txn.query('sync_queue',
          where: "entity_type = 'meal_delete' AND local_id = ?",
          whereArgs: [localId],
          limit: 1);
      if (rows.isEmpty) return false;
      final payload = jsonDecode(rows.single['payload_json'] as String) as Map;
      if (!DateTime.parse(payload['undoUntil'] as String)
          .isAfter(DateTime.now())) {
        return false;
      }
      await txn.delete('sync_queue',
          where: 'id = ?', whereArgs: [rows.single['id']]);
      return true;
    });
  }

  Future<String?> mealRemoteId(String localId) async {
    final d = await db;
    final rows = await d.query('meals',
        columns: ['remote_id'],
        where: 'local_id = ?',
        whereArgs: [localId],
        limit: 1);
    return rows.firstOrNull?['remote_id'] as String?;
  }

  Future<void> completeMealDeletion(String localId) async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.delete('meals', where: 'local_id = ?', whereArgs: [localId]);
      await txn.delete('sync_queue',
          where: "local_id = ? AND entity_type IN ('meal', 'meal_delete')",
          whereArgs: [localId]);
    });
  }

  Future<List<MealTemplateRecord>> getMealTemplates() async {
    final d = await db;
    final rows = await d.query('meal_templates');
    return rows
        .map((r) => MealTemplateRecord(
              localId: r['local_id'] as String,
              name: r['name'] as String,
              mealType: r['meal_type'] as String,
              calories: (r['calories'] as num).toDouble(),
              protein: (r['protein'] as num).toDouble(),
              carbs: (r['carbs'] as num).toDouble(),
              fat: (r['fat'] as num).toDouble(),
            ))
        .toList();
  }

  Future<void> upsertMealTemplate(MealTemplateRecord t) async {
    final d = await db;
    await d.insert(
      'meal_templates',
      {
        'local_id': t.localId,
        'name': t.name,
        'meal_type': t.mealType,
        'calories': t.calories,
        'protein': t.protein,
        'carbs': t.carbs,
        'fat': t.fat,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteMealTemplate(String localId) async {
    final d = await db;
    await d
        .delete('meal_templates', where: 'local_id = ?', whereArgs: [localId]);
  }

  Future<List<HydrationRecord>> getHydrationHistory() async {
    final d = await db;
    final rows = await d.query('hydration_logs', orderBy: 'date_key DESC');
    return [
      for (final row in rows)
        HydrationRecord(
            dateKey: row['date_key'] as String,
            amountMl: row['amount_ml'] as int,
            targetMl: row['target_ml'] as int),
    ];
  }

  Future<HydrationRecord> getHydration(String dateKey) async {
    final d = await db;
    final rows = await d.query('hydration_logs',
        where: 'date_key = ?', whereArgs: [dateKey], limit: 1);
    if (rows.isEmpty) {
      return HydrationRecord(dateKey: dateKey);
    }
    return HydrationRecord(
      dateKey: dateKey,
      amountMl: (rows.first['amount_ml'] as num?)?.toInt() ?? 0,
      targetMl: (rows.first['target_ml'] as num?)?.toInt() ?? 3000,
    );
  }

  Future<void> upsertHydration(HydrationRecord record) async {
    final d = await db;
    await d.insert(
      'hydration_logs',
      {
        'date_key': record.dateKey,
        'amount_ml': record.amountMl,
        'target_ml': record.targetMl,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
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
              date: DateTime.tryParse(r['recorded_at'] as String) ??
                  DateTime.now(),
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

  // ---- PRs, FAVORITES & REVIEWS ----
  Future<Map<String, PersonalRecord>> getPersonalRecords() async {
    final d = await db;
    final rows = await d.query('personal_records');
    final map = <String, PersonalRecord>{};
    for (final r in rows) {
      final pr = PersonalRecord(
        exerciseName: r['exercise_name'] as String,
        maxWeight: (r['max_weight'] as num).toDouble(),
        maxReps: r['max_reps'] as int,
        achievedAt:
            DateTime.tryParse(r['achieved_at'] as String) ?? DateTime.now(),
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

  /// Makes the favourites exactly [names] (used when another device changed them).
  Future<void> replaceFavorites(Set<String> names) async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.delete('favorites');
      for (final name in names) {
        await txn.insert('favorites', {'exercise_name': name},
            conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }

  /// An older sync saved each weigh-in twice: once under the phone's own id and
  /// once under the server's. Keeps the phone's copy.
  Future<void> removeDuplicateBodyMetrics() async {
    final d = await db;
    await d.delete('body_metrics',
        where: '''remote_id IS NOT NULL AND local_id = remote_id AND EXISTS (
            SELECT 1 FROM body_metrics other
            WHERE other.remote_id = body_metrics.remote_id
              AND other.local_id <> body_metrics.local_id)''');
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
      await d.delete('favorites',
          where: 'exercise_name = ?', whereArgs: [exerciseName]);
    }
  }

  Future<List<ExerciseReviewRecord>> getReviews(String exerciseId) async {
    final d = await db;
    final rows = await d.query(
      'exercise_reviews',
      where: 'exercise_id = ?',
      whereArgs: [exerciseId],
      orderBy: 'created_at DESC',
      limit: 50,
    );
    return rows
        .map((r) => ExerciseReviewRecord(
              localId: r['local_id'] as String,
              remoteId: r['remote_id'] as String?,
              exerciseId: r['exercise_id'] as String,
              author: r['author'] as String,
              rating: r['rating'] as int,
              comment: r['comment'] as String,
              helpful: r['helpful'] as int,
              createdAt: DateTime.tryParse(r['created_at'] as String) ??
                  DateTime.now(),
              pending: (r['pending'] as int) == 1,
            ))
        .toList();
  }

  Future<void> upsertReview(ExerciseReviewRecord review) async {
    final d = await db;
    await d.insert(
      'exercise_reviews',
      {
        'local_id': review.localId,
        'remote_id': review.remoteId,
        'exercise_id': review.exerciseId,
        'author': review.author,
        'rating': review.rating,
        'comment': review.comment,
        'helpful': review.helpful,
        'created_at': review.createdAt.toIso8601String(),
        'pending': review.pending ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- CHAT MESSAGES ----
  Future<void> pruneExpiredChats() async {
    final d = await db;
    final cutoff = DateTime.now().subtract(chatRetention);
    final where =
        "julianday(created_at) <= julianday(CASE WHEN substr(created_at, -1) = 'Z' THEN ? ELSE ? END)";
    final args = [cutoff.toUtc().toIso8601String(), cutoff.toIso8601String()];
    await d.transaction((txn) async {
      await txn.delete('sync_queue',
          where:
              "entity_type = 'chat' AND ($where OR local_id IN (SELECT local_id FROM chat_messages WHERE $where))",
          whereArgs: [...args, ...args]);
      await txn.delete('chat_messages', where: where, whereArgs: args);
    });
  }

  Future<List<ChatMessageRecord>> getChatMessages(String room,
      {int limit = 200}) async {
    final d = await db;
    await pruneExpiredChats();
    final rows = await d.query(
      'chat_messages',
      where: 'room = ?',
      whereArgs: [room],
      orderBy: 'julianday(created_at) DESC',
      limit: limit,
    );
    return rows.reversed.map((r) {
      final rawStatus = (r['send_status'] as String?) ?? 'sent';
      final isPending = (r['pending'] as int) == 1;
      final status = switch (rawStatus) {
        'sending' => ChatSendStatus.sending,
        'failed' => ChatSendStatus.failed,
        _ => isPending ? ChatSendStatus.sending : ChatSendStatus.sent,
      };
      return ChatMessageRecord(
        localId: r['local_id'] as String,
        remoteId: r['remote_id'] as String?,
        room: r['room'] as String,
        senderId: r['sender_id'] as String,
        senderName: r['sender_name'] as String,
        message: r['message'] as String,
        messageType: r['message_type'] as String,
        createdAt:
            DateTime.tryParse(r['created_at'] as String) ?? DateTime.now(),
        pending: isPending,
        sendStatus: status,
        errorMessage: r['error_message'] as String?,
      );
    }).toList();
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
        'created_at': msg.createdAt.toUtc().toIso8601String(),
        'pending': msg.pending ? 1 : 0,
        'send_status': msg.sendStatus.name,
        'error_message': msg.errorMessage,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- CARDIO & STEP TRACKING ----
  Future<List<DailyStepRecord>> getDailySteps({int? limit = 30}) async {
    final d = await db;
    final rows =
        await d.query('daily_steps', orderBy: 'date_key DESC', limit: limit);
    return rows
        .map((r) => DailyStepRecord(
              dateKey: r['date_key'] as String,
              measuredSteps: (r['measured_steps'] as num?)?.toInt() ?? 0,
              manualSteps: (r['manual_steps'] as num?)?.toInt() ?? 0,
              goalSteps: (r['goal_steps'] as num?)?.toInt() ?? 8000,
              distanceKm: (r['distance_km'] as num?)?.toDouble() ?? 0,
              caloriesBurned: (r['calories_burned'] as num?)?.toInt() ?? 0,
              activeMinutes: (r['active_minutes'] as num?)?.toInt() ?? 0,
              hourlyMeasuredSteps: DailyStepRecord.decodeStepHours(
                  jsonDecode((r['hourly_steps_json'] as String?) ?? '{}')),
              source: (r['source'] as String?) ?? 'device_sensor',
              synced: (r['synced'] as int? ?? 0) == 1,
              updatedAt:
                  DateTime.tryParse((r['updated_at'] as String?) ?? '') ??
                      DateTime.now(),
            ))
        .toList();
  }

  Future<void> upsertDailyStep(DailyStepRecord rec,
      {bool queueForSync = false}) async {
    final d = await db;
    await d.transaction((txn) async {
      final data = rec.toJson();
      await txn.insert(
        'daily_steps',
        {
          'date_key': rec.dateKey,
          'measured_steps': rec.measuredSteps,
          'manual_steps': rec.manualSteps,
          'goal_steps': rec.goalSteps,
          'distance_km': rec.distanceKm,
          'calories_burned': rec.caloriesBurned,
          'active_minutes': rec.activeMinutes,
          'hourly_steps_json': jsonEncode(data['hourlyMeasuredSteps'] ?? {}),
          'source': rec.source,
          'updated_at': rec.updatedAt.toIso8601String(),
          'synced': rec.synced ? 1 : 0,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (queueForSync) {
        await txn.delete('sync_queue',
            where: 'entity_type = ? AND local_id = ?',
            whereArgs: ['cardio_steps', rec.dateKey]);
        await txn.insert('sync_queue', {
          'entity_type': 'cardio_steps',
          'local_id': rec.dateKey,
          'payload_json': jsonEncode(data),
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    });
  }

  Future<List<CardioSessionRecord>> getCardioSessions(
      {int? limit = 100}) async {
    final d = await db;
    final rows = await d.query('cardio_sessions',
        orderBy: 'completed_at DESC', limit: limit);
    return rows.map((r) {
      List<CardioRoutePoint> routePts = const [];
      try {
        final rawPts =
            jsonDecode((r['route_points_json'] as String?) ?? '[]') as List;
        routePts = rawPts
            .whereType<Map>()
            .map((e) => CardioRoutePoint.fromJson(Map<String, dynamic>.from(e)))
            .where((point) => point.lat.abs() <= 90 && point.lng.abs() <= 180)
            .toList();
      } catch (_) {}
      final distKm = (r['distance_km'] as num?)?.toDouble() ?? 0;
      final distSrc = (r['distance_source'] as String?) ??
          (routePts.length >= 2
              ? 'gps_measured'
              : (distKm > 0 ? 'manual' : 'none'));
      return CardioSessionRecord(
        localId: r['local_id'] as String,
        remoteId: r['remote_id'] as String?,
        activityType: r['activity_type'] as String,
        title: r['title'] as String,
        durationMinutes: (r['duration_minutes'] as num?)?.toInt() ?? 1,
        recordedSeconds: (r['duration_seconds'] as num?)?.toInt(),
        distanceKm: distKm,
        distanceSource: distSrc,
        routePoints: routePts,
        calories: (r['calories'] as num?)?.toInt() ?? 0,
        avgHeartRate: (r['avg_heart_rate'] as num?)?.toInt(),
        steps: (r['steps'] as num?)?.toInt() ?? 0,
        intensity: (r['intensity'] as String?) ?? 'Moderate',
        source: (r['source'] as String?) ?? 'manual',
        notes: (r['notes'] as String?) ?? '',
        completedAt: DateTime.tryParse((r['completed_at'] as String?) ?? '') ??
            DateTime.now(),
        synced: (r['synced'] as int? ?? 0) == 1,
        startedAt: DateTime.tryParse((r['started_at'] as String?) ?? ''),
      );
    }).toList();
  }

  Future<bool> hasSavedCardioSession(String localId) async {
    final d = await db;
    final rows = await d.query(
      'cardio_sessions',
      columns: ['local_id'],
      where: 'local_id = ?',
      whereArgs: [localId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> upsertCardioSession(CardioSessionRecord s,
      {bool queueForSync = false}) async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.insert(
        'cardio_sessions',
        {
          'local_id': s.localId,
          'remote_id': s.remoteId,
          'activity_type': s.activityType,
          'title': s.title,
          'duration_minutes': s.durationMinutes,
          'duration_seconds': s.recordedSeconds,
          'distance_km': s.distanceKm,
          'distance_source': s.distanceSource,
          'route_points_json':
              jsonEncode(s.routePoints.map((pt) => pt.toJson()).toList()),
          'calories': s.calories,
          'avg_heart_rate': s.avgHeartRate,
          'steps': s.steps,
          'intensity': s.intensity,
          'source': s.source,
          'notes': s.notes,
          'completed_at': s.completedAt.toIso8601String(),
          'started_at': s.startedAt?.toUtc().toIso8601String(),
          'synced': s.synced ? 1 : 0,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (queueForSync) {
        await txn.delete(
          'sync_queue',
          where: 'entity_type = ? AND local_id = ?',
          whereArgs: ['cardio_session', s.localId],
        );
        await txn.insert('sync_queue', {
          'entity_type': 'cardio_session',
          'local_id': s.localId,
          'payload_json': jsonEncode(s.toJson()),
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    });
  }

  Future<void> deleteCardioSession(String localId) async {
    final d = await db;
    await d
        .delete('cardio_sessions', where: 'local_id = ?', whereArgs: [localId]);
  }

  Future<void> deleteChatMessage(String localOrRemoteId) async {
    final d = await db;
    await d.delete(
      'chat_messages',
      where: 'local_id = ? OR remote_id = ?',
      whereArgs: [localOrRemoteId, localOrRemoteId],
    );
  }

  // ---- COMMUNITY POSTS ----
  Future<List<CommunityPostRecord>> getCommunityPosts() async {
    final d = await db;
    final rows =
        await d.query('community_posts', orderBy: 'created_at DESC', limit: 60);
    return rows.map((r) {
      final rawComments = jsonDecode(r['comments_json'] as String) as List;
      return CommunityPostRecord(
        localId: r['local_id'] as String,
        remoteId: r['remote_id'] as String?,
        authorId: (r['author_id'] as String?) ?? '',
        authorName: r['author_name'] as String,
        category: r['category'] as String,
        content: r['content'] as String,
        likesCount: r['likes_count'] as int,
        likedByMe: (r['liked_by_me'] as int) == 1,
        comments: rawComments
            .map((c) => CommunityCommentRecord.fromJson(
                Map<String, dynamic>.from(c as Map)))
            .toList(),
        createdAt:
            DateTime.tryParse(r['created_at'] as String) ?? DateTime.now(),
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
        'author_id': post.authorId,
        'author_name': post.authorName,
        'category': post.category,
        'content': post.content,
        'likes_count': post.likesCount,
        'liked_by_me': post.likedByMe ? 1 : 0,
        'comments_json': jsonEncode(post.comments
            .map((c) => {
                  '_id': c.id,
                  'authorId': c.authorId,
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

  Future<void> deleteCommunityPost(String localOrRemoteId) async {
    final d = await db;
    await d.delete(
      'community_posts',
      where: 'local_id = ? OR remote_id = ?',
      whereArgs: [localOrRemoteId, localOrRemoteId],
    );
  }

  /// Swaps an offline draft for the server copy so the post isn't listed twice.
  Future<void> replaceCommunityDraft(
      String draftLocalId, CommunityPostRecord published) async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.delete('community_posts',
          where: 'local_id = ?', whereArgs: [draftLocalId]);
      await txn.delete('sync_queue',
          where: 'entity_type = ? AND local_id = ?',
          whereArgs: ['post', draftLocalId]);
    });
    await upsertCommunityPost(published);
  }

  // ---- SYNC QUEUE ----
  Future<int?> saveStreakCheckIn({
    required String key,
    required String dates,
    required String day,
    Map<String, dynamic>? payload,
  }) async {
    final d = await db;
    return d.transaction((txn) async {
      await txn.insert('kv_store', {'k': key, 'v': dates},
          conflictAlgorithm: ConflictAlgorithm.replace);
      if (payload == null) return null;
      return txn.insert('sync_queue', {
        'entity_type': 'streak_checkin',
        'local_id': day,
        'payload_json': jsonEncode(payload),
        'created_at': DateTime.now().toIso8601String(),
      });
    });
  }

  Future<void> enqueueSync(
      String entityType, String localId, Map<String, dynamic> payload) async {
    final database = await db;
    await database.transaction((transaction) async {
      if (entityType == 'cardio_steps' ||
          entityType == 'user_data' ||
          entityType == 'workout_update' ||
          entityType == 'workout_delete' ||
          entityType == 'cardio_delete' ||
          entityType == 'plan_delete' ||
          entityType == 'profile' ||
          entityType == 'onboarding' ||
          entityType == 'fcm_register') {
        await transaction.delete(
          'sync_queue',
          where: 'entity_type = ? AND local_id = ?',
          whereArgs: [entityType, localId],
        );
      }
      await transaction.insert('sync_queue', {
        'entity_type': entityType,
        'local_id': localId,
        'payload_json': jsonEncode(payload),
        'created_at': DateTime.now().toIso8601String(),
      });
    });
  }

  /// Cancels a delete still inside its undo window. 1 = cancelled,
  /// 0 = nothing queued, -1 = the window has passed.
  Future<int> cancelDeferredDelete(String entityType, String localId) async {
    final d = await db;
    return d.transaction((txn) async {
      final rows = await txn.query('sync_queue',
          where: 'entity_type = ? AND local_id = ?',
          whereArgs: [entityType, localId]);
      if (rows.isEmpty) return 0;
      var cancelled = 0;
      for (final row in rows) {
        final payload = jsonDecode(row['payload_json'] as String) as Map;
        final notBefore = DateTime.tryParse('${payload['notBefore'] ?? ''}');
        if (notBefore == null || !notBefore.isAfter(DateTime.now())) return -1;
        await txn.delete('sync_queue', where: 'id = ?', whereArgs: [row['id']]);
        cancelled = 1;
      }
      return cancelled;
    });
  }

  Future<List<Map<String, dynamic>>> getSyncQueue() async {
    final d = await db;
    return d.query('sync_queue', orderBy: 'id ASC');
  }

  Future<bool> hasPendingOnboarding(String owner) async {
    final d = await db;
    final rows = await d.query('sync_queue',
        columns: ['id'],
        where: 'entity_type = ? AND local_id = ?',
        whereArgs: ['onboarding', 'onboarding-profile'],
        limit: 1);
    return rows.isNotEmpty;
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
      'workout_owners',
      'plans',
      'custom_splits',
      'meals',
      'hydration_logs',
      'meal_templates',
      'body_metrics',
      'personal_records',
      'pr_capsules',
      'favorites',
      'exercise_reviews',
      'chat_messages',
      'community_posts',
      'daily_steps',
      'cardio_sessions',
      'sync_queue',
    ]) {
      await d.delete(table);
    }
  }
}
