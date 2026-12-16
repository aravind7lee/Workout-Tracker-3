import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/services/local_db.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory folder;
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    folder = await Directory.systemTemp.createTemp('grindx-undo-');
    await databaseFactory.setDatabasesPath(folder.path);
    SharedPreferences.setMockInitialValues({});
  });
  tearDownAll(() async {
    await (await LocalDb.instance.db).close();
    await folder.delete(recursive: true);
  });

  test('Deleted workouts and cardio come back exactly with Undo', () async {
    final state = AppState();
    addTearDown(state.dispose);
    final db = LocalDb.instance;
    final workout = WorkoutSessionRecord(
      localId: 'w-1',
      title: 'Push day',
      durationMinutes: 45,
      calories: 300,
      totalVolume: 4200,
      exercises: const [],
      completedAt: DateTime(2026, 12, 1, 18),
    );
    await db.upsertWorkout(workout);
    await state.deleteWorkoutSession(workout);
    expect((await db.getWorkouts()).where((w) => w.localId == 'w-1'), isEmpty);
    expect(await state.undoDeleteWorkoutSession(workout), isTrue);
    final restored =
        (await db.getWorkouts()).singleWhere((w) => w.localId == 'w-1');
    expect(restored.title, 'Push day');
    expect(restored.totalVolume, 4200);

    final cardio = CardioSessionRecord(
      localId: 'c-1',
      activityType: 'Running',
      title: 'Evening run',
      durationMinutes: 30,
      startedAt: DateTime(2026, 12, 1, 19),
      completedAt: DateTime(2026, 12, 1, 19, 30),
    );
    await db.upsertCardioSession(cardio);
    await state.deleteCardioSession(cardio);
    expect(state.cardioSessions.where((s) => s.localId == 'c-1'), isEmpty);
    expect(await state.undoDeleteCardioSession(cardio), isTrue);
    expect(state.cardioSessions.single.title, 'Evening run');
  });

  test('A queued delete can be cancelled only inside its window', () async {
    final db = LocalDb.instance;
    await db.enqueueSync('workout_delete', 'w-2', {
      'remoteId': 'r-2',
      'notBefore':
          DateTime.now().add(const Duration(seconds: 5)).toIso8601String(),
    });
    expect(await db.cancelDeferredDelete('workout_delete', 'w-2'), 1);
    expect(await db.cancelDeferredDelete('workout_delete', 'w-2'), 0);
    await db.enqueueSync('workout_delete', 'w-3', {
      'remoteId': 'r-3',
      'notBefore':
          DateTime.now().subtract(const Duration(seconds: 1)).toIso8601String(),
    });
    expect(await db.cancelDeferredDelete('workout_delete', 'w-3'), -1);
    final queued = await db.getSyncQueue();
    expect(
        queued.map(
            (row) => jsonDecode(row['payload_json'] as String)['remoteId']),
        ['r-3']);
  });
}
