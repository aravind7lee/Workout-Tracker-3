import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/services/local_db.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('A changed daily step goal is saved for the next launch', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final folder = await Directory.systemTemp.createTemp('grindx-step-goal-');
    await databaseFactory.setDatabasesPath(folder.path);
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    addTearDown(() async {
      state.dispose();
      await (await LocalDb.instance.db).close();
      await folder.delete(recursive: true);
    });

    await state.setDailyStepGoal(10000);

    expect(state.dailyStepGoal, 10000);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('daily_step_goal'), 10000);
    expect(await LocalDb.instance.getKV('daily_step_goal'), '10000');
  });
}
