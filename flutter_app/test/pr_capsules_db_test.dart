import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/models/pr_capsule.dart';
import 'package:grindx_app/services/local_db.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

void main() {
  test(
      'v8 migration preserves workouts and capsules unlock once for their owner',
      () async {
    sqfliteFfiInit();
    final folder = await Directory.systemTemp.createTemp('grindx-capsules-');
    databaseFactory = databaseFactoryFfi;
    await databaseFactory.setDatabasesPath(folder.path);
    final legacy = await databaseFactory.openDatabase(
      path.join(folder.path, 'grindx_offline_v1.db'),
      options: OpenDatabaseOptions(
          version: 8,
          onCreate: (db, version) async {
            await db.execute('''
          CREATE TABLE workouts (
            local_id TEXT PRIMARY KEY, remote_id TEXT, title TEXT, category TEXT,
            muscle TEXT, duration_minutes INTEGER, calories INTEGER,
            total_volume REAL, exercises_json TEXT, completed_at TEXT,
            synced INTEGER, is_public INTEGER, notes TEXT, rating INTEGER
          )
        ''');
            await db.insert(
                'workouts', {'local_id': 'existing', 'title': 'Saved on v8'});
          }),
    );
    await legacy.close();
    final db = LocalDb.instance;
    final migrated = await db.db;
    addTearDown(() async {
      await migrated.close();
      await folder.delete(recursive: true);
    });
    expect(await migrated.getVersion(), 11);
    expect((await migrated.query('workouts')).single['title'], 'Saved on v8');

    final bytes = Uint8List.fromList([1, 2, 3]);
    const capsule =
        PrCapsule(id: 'goal', exercise: 'Bench Press', targetKg: 75);
    await db.addPrCapsule('athlete', capsule, bytes);
    expect(await db.prCapsules('other'), isEmpty);

    WorkoutSessionRecord workout(List<ExerciseSetLog> sets) =>
        WorkoutSessionRecord(
          localId: 'new-workout',
          title: 'Push day',
          durationMinutes: 20,
          calories: 40,
          totalVolume: 1000,
          completedAt: DateTime(2026),
          exercises: [
            WorkoutExerciseLog(exerciseName: 'bench press', sets: sets)
          ],
        );
    await db.saveWorkoutAndUnlockCapsules(
        'athlete',
        workout(const [
          ExerciseSetLog(reps: 8, weight: 80, setType: 'warmup'),
          ExerciseSetLog(reps: 8, weight: 80, completed: false),
          ExerciseSetLog(reps: 8, weight: 70),
        ]));
    expect(await db.prCapsuleAudio('athlete', 'goal'), isNull);
    final matched = workout(const [ExerciseSetLog(reps: 8, weight: 75)]);
    final unlocked = await db.saveWorkoutAndUnlockCapsules('athlete', matched);
    expect(unlocked.map((capsule) => capsule.id), ['goal']);
    expect(await db.saveWorkoutAndUnlockCapsules('athlete', matched), isEmpty);
    expect(await db.revealPrCapsule('athlete', 'goal'), isTrue);
    expect(await db.revealPrCapsule('athlete', 'goal'), isFalse);
    expect(await db.prCapsuleAudio('athlete', 'goal'), bytes);
    expect(await db.prCapsuleAudio('other', 'goal'), isNull);
    await db.deletePrCapsule('athlete', 'goal');
    expect(await db.prCapsuleAudio('athlete', 'goal'), isNull);
  });
}
