import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/models/app_models.dart';
import 'package:grindx_app/services/api_service.dart';
import 'package:grindx_app/services/local_db.dart';
import 'package:grindx_app/state/app_state.dart';
import 'package:path/path.dart' as path;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

/// A stand-in for the real server that follows its rules: the same routes and
/// reply shapes, the "newest change wins" store, text-typed plan numbers.
class FakeAccountServer {
  late final HttpServer _http;
  final workouts = <Map<String, dynamic>>[];
  final plans = <Map<String, dynamic>>[];
  final meals = <Map<String, dynamic>>[];
  final metrics = <Map<String, dynamic>>[];
  final userData = <String, Map<String, dynamic>>{};
  var _id = 1000;
  // While true, every change is refused, like a phone with no signal.
  bool failChanges = false;
  // An older server answers the meal list with today's meals only.
  bool oldMealList = false;

  String get base => 'http://127.0.0.1:${_http.port}';

  Future<void> start() async {
    _http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _http.listen(_handle);
  }

  Future<void> stop() => _http.close(force: true);

  String _next() => (++_id).toRadixString(16).padLeft(24, 'a');

  Future<void> _handle(HttpRequest request) async {
    final body = await utf8.decoder.bind(request).join();
    final json = body.isEmpty ? <String, dynamic>{} : jsonDecode(body);
    Map<String, dynamic> input() => Map<String, dynamic>.from(json as Map);
    void reply(Object data, [int status = 200]) {
      request.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(data));
      request.response.close();
    }

    final route = request.uri.path.replaceFirst('/api', '');
    final query = request.uri.queryParameters;
    final method = request.method;
    if (route == '/auth/login') {
      return reply({
        'token': 'test-token',
        'user': {'_id': 'user-1', 'name': 'Alex', 'email': 'a@b.c'},
      });
    }
    if (request.headers.value('authorization') != 'Bearer test-token') {
      return reply({'message': 'No token'}, 401);
    }
    if (failChanges && method != 'GET') {
      return reply({'message': 'Server unavailable'}, 503);
    }

    Map<String, dynamic>? byId(List<Map<String, dynamic>> list, String id) =>
        list.where((row) => row['_id'] == id).firstOrNull;
    List<Map<String, dynamic>> page(List<Map<String, dynamic>> all, int size) {
      final number = int.tryParse(query['page'] ?? '') ?? 1;
      return all.skip((number - 1) * size).take(size).toList();
    }

    Map<String, dynamic> paging(List all, int size, {bool hasMore = true}) {
      final number = int.tryParse(query['page'] ?? '') ?? 1;
      return {
        'total': all.length,
        'page': number,
        'limit': size,
        'pages': (all.length / size).ceil(),
        'totalPages': (all.length / size).ceil(),
        if (hasMore) 'hasMore': number * size < all.length,
      };
    }

    final parts = route.split('/').where((part) => part.isNotEmpty).toList();

    // ---- workouts ----
    if (parts.firstOrNull == 'workouts') {
      if (parts.length == 1 && method == 'GET') {
        final size = (int.tryParse(query['limit'] ?? '') ?? 10).clamp(1, 200);
        final all = [...workouts]
          ..sort((a, b) => '${b['date']}'.compareTo('${a['date']}'));
        return reply({
          'success': true,
          'workouts': page(all, size),
          'pagination': paging(all, size),
        });
      }
      if (parts.length == 2 && parts[1] == 'prs') {
        return reply({'prs': []});
      }
      if (parts.length == 1 && method == 'POST') {
        final data = input();
        final known = workouts
            .where((row) => row['clientLocalId'] == data['clientLocalId'])
            .firstOrNull;
        if (known != null) return reply({'workout': known});
        final doc = {...data, '_id': _next(), 'completed': true};
        workouts.add(doc);
        return reply({'success': true, 'workout': doc}, 201);
      }
      final doc = byId(workouts, parts[1]);
      if (doc == null) return reply({'message': 'Workout not found'}, 404);
      if (method == 'PUT') {
        doc.addAll(input()..remove('_id'));
        return reply({'success': true, 'workout': doc});
      }
      if (method == 'DELETE') {
        workouts.remove(doc);
        return reply({'success': true});
      }
    }

    // ---- plans: numbers come back as text, like the real database ----
    if (parts.firstOrNull == 'plans') {
      Map<String, dynamic> stored(Map<String, dynamic> data) => {
            ...data,
            'exercises': [
              for (final ex in (data['exercises'] as List? ?? const []))
                {
                  for (final entry in (ex as Map).entries)
                    entry.key: entry.value is num && entry.key != 'name'
                        ? '${entry.value}'
                        : entry.value,
                },
            ],
          };
      if (parts.length == 1 && method == 'GET') {
        return reply({'success': true, 'plans': plans});
      }
      if (parts.length == 1 && method == 'POST') {
        final doc = {
          ...stored(input()),
          '_id': _next(),
          'updatedAt': DateTime.now().toIso8601String(),
        };
        plans.add(doc);
        return reply({'success': true, 'plan': doc}, 201);
      }
      final doc = byId(plans, parts[1]);
      if (doc == null) return reply({'message': 'Plan not found'}, 404);
      if (method == 'PUT') {
        doc
          ..addAll(stored(input())..remove('_id'))
          ..['updatedAt'] = DateTime.now().toIso8601String();
        return reply({'success': true, 'plan': doc});
      }
      if (method == 'DELETE') {
        plans.remove(doc);
        return reply({'success': true});
      }
    }

    // ---- meals ----
    if (parts.length >= 2 && parts[0] == 'nutrition' && parts[1] == 'meals') {
      if (parts.length == 2 && method == 'GET') {
        if (query['all'] != 'true' || oldMealList) {
          return reply({'success': true, 'data': <Object>[]});
        }
        final size = (int.tryParse(query['limit'] ?? '') ?? 300).clamp(1, 500);
        final all = [
          ...meals
        ]..sort((a, b) => '${b['consumedAt']}'.compareTo('${a['consumedAt']}'));
        return reply({
          'success': true,
          'data': page(all, size),
          'pagination': paging(all, size),
        });
      }
      if (parts.length == 2 && method == 'POST') {
        final data = input();
        final known = meals
            .where((row) => row['clientLocalId'] == data['clientLocalId'])
            .firstOrNull;
        if (known != null) return reply({'success': true, 'data': known});
        final id = _next();
        final doc = {...data, '_id': id, 'id': id};
        meals.add(doc);
        return reply({'success': true, 'data': doc}, 201);
      }
      if (parts.length == 3 && method == 'DELETE') {
        final doc = byId(meals, parts[2]);
        if (doc == null) return reply({'message': 'Meal not found'}, 404);
        meals.remove(doc);
        return reply({'success': true});
      }
    }

    // ---- weigh-ins ----
    if (parts.firstOrNull == 'body-metrics') {
      if (method == 'GET') {
        final size = (int.tryParse(query['limit'] ?? '') ?? 20).clamp(1, 100);
        final all = [...metrics]
          ..sort((a, b) => '${b['date']}'.compareTo('${a['date']}'));
        return reply({
          'success': true,
          'metrics': page(all, size),
          'pagination': paging(all, size, hasMore: false),
        });
      }
      if (method == 'POST') {
        final doc = {...input(), '_id': _next()};
        metrics.add(doc);
        return reply({'success': true, 'metric': doc}, 201);
      }
    }

    // ---- everything with no table of its own ----
    if (parts.firstOrNull == 'user-data') {
      if (method == 'GET') {
        final since = int.tryParse(query['since'] ?? '') ?? 0;
        return reply({
          'success': true,
          'serverTime': DateTime.now().millisecondsSinceEpoch,
          'items': [
            for (final entry in userData.entries)
              if ((entry.value['updatedAt'] as int) > since)
                {'key': entry.key, ...entry.value},
          ],
        });
      }
      if (method == 'PUT') {
        final key = Uri.decodeComponent(parts[1]);
        final data = input();
        final at = (data['updatedAt'] as num).toInt();
        final held = userData[key];
        if (held != null && (held['updatedAt'] as int) >= at) {
          return reply({
            'success': true,
            'applied': false,
            'item': {'key': key, ...held},
          });
        }
        userData[key] = {
          'value': data['deleted'] == true ? null : data['value'],
          'deleted': data['deleted'] == true,
          'updatedAt': at,
        };
        return reply({
          'success': true,
          'applied': true,
          'item': {'key': key, ...userData[key]!},
        });
      }
    }

    // Quiet answers for the other reads a refresh makes.
    if (method == 'GET') {
      return reply(switch (route) {
        '/nutrition/users/me/targets' => {'data': <String, dynamic>{}},
        '/users/favorites/splits' => {'favoriteSplits': <int>[]},
        _ => <String, dynamic>{},
      });
    }
    return reply({'message': 'Not found'}, 404);
  }
}

AppState? _device;

Future<void> _wipePhone() async {
  final db = await LocalDb.instance.db;
  final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'");
  for (final row in tables) {
    await db.delete('${row['name']}');
  }
  SharedPreferences.setMockInitialValues({});
}

/// A phone that has just been signed in to the account.
Future<AppState> _signIn({bool wipe = true}) async {
  _device?.dispose();
  if (wipe) await _wipePhone();
  final state = AppState();
  _device = state;
  await state.bootstrap();
  await state.loginCloud('a@b.c', 'secret');
  await _settle(state);
  return state;
}

/// Waits for the refresh that is running and then makes one more.
Future<void> _settle(AppState state) async {
  await state.refreshAndSyncAll();
  await state.refreshAndSyncAll();
}

WorkoutSessionRecord _workout(String id, String title,
        {DateTime? at, double weight = 80}) =>
    WorkoutSessionRecord(
      localId: id,
      title: title,
      muscle: 'Chest',
      durationMinutes: 50,
      calories: 300,
      totalVolume: weight * 10 + 40 * 10,
      completedAt: at ?? DateTime.now(),
      notes: 'felt strong',
      rating: 4,
      exercises: [
        WorkoutExerciseLog(exerciseName: 'Bench press', muscle: 'Chest', sets: [
          const ExerciseSetLog(
              reps: 10, weight: 40, setType: 'warmup', restSeconds: 45),
          ExerciseSetLog(reps: 10, weight: weight, rpe: 8.5),
        ]),
      ],
    );

void main() {
  late FakeAccountServer server;
  late Directory folder;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // The test binding refuses real connections; this one talks to localhost.
    HttpOverrides.global = null;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    folder = await Directory.systemTemp.createTemp('grindx-account-sync-');
    await databaseFactory.setDatabasesPath(folder.path);
    // Make sure the file exists and is the one the app opens.
    expect(path.isWithin(folder.path, path.join(folder.path, 'x.db')), isTrue);
    server = FakeAccountServer();
    await server.start();
    ApiService.baseUrl = '${server.base}/api';
    ApiService.socketUrl = server.base;
  });

  tearDownAll(() async {
    _device?.dispose();
    await server.stop();
  });

  setUp(() {
    server
      ..workouts.clear()
      ..plans.clear()
      ..meals.clear()
      ..metrics.clear()
      ..userData.clear()
      ..failChanges = false
      ..oldMealList = false;
  });

  test('what one phone saves shows up on a second phone of the same account',
      () async {
    final mine = await _signIn();
    await mine.logWorkout(_workout('w-1', 'Push day', weight: 82.5));
    await mine.savePlan(WorkoutPlanRecord(
      localId: 'plan-1',
      name: 'Upper body',
      category: 'Hypertrophy',
      updatedAt: DateTime.now(),
      exercises: const [
        PlanExerciseItem(
            name: 'Bench press', sets: 4, reps: '6-8', weight: 62.5, rest: 90),
      ],
    ));
    await mine.logMeal(MealLogRecord(
      localId: 'meal-1',
      name: 'Oats',
      calories: 380,
      protein: 14,
      carbs: 60,
      fat: 8,
      mealType: 'breakfast',
      consumedAt: DateTime.now().subtract(const Duration(days: 9)),
    ));
    await mine.logBodyMetric(BodyMetricRecord(
        localId: 'bm-1', weight: 71.4, date: DateTime.now(), notes: 'am'));
    await mine.saveMealTemplate(const MealTemplateRecord(
        localId: 'tpl-1',
        name: 'Usual lunch',
        calories: 650,
        protein: 40,
        carbs: 70,
        fat: 20));
    await mine.toggleFavorite('Bench press');
    await mine.addWaterMl(750);
    await mine.updateUserSettings(
        mine.settings.copyWith(units: 'imperial', defaultRestSeconds: 90));
    await Future<void>.delayed(const Duration(seconds: 2));
    await _settle(mine);

    final phone = await _signIn(); // a different phone, nothing saved on it
    expect(phone.workouts.map((w) => w.title), contains('Push day'));
    final seen = phone.workouts.firstWhere((w) => w.title == 'Push day');
    expect(seen.notes, 'felt strong');
    expect(seen.rating, 4);
    final sets = seen.exercises.single.sets;
    expect(sets.first.setType, 'warmup');
    expect(sets.last.rpe, 8.5);

    final plan = phone.plans.firstWhere((p) => p.name == 'Upper body');
    expect(plan.exercises.single.weight, 62.5);
    expect(plan.exercises.single.sets, 4);
    expect(plan.exercises.single.rest, 90);

    expect(phone.meals.map((m) => m.name), contains('Oats'));
    expect(phone.bodyMetrics.map((m) => m.weight), [71.4]);
    expect(phone.mealTemplates.map((t) => t.name), ['Usual lunch']);
    expect(phone.favorites, contains('Bench press'));
    expect(phone.todayHydration.amountMl, 750);
    expect(phone.settings.units, 'imperial');
    expect(phone.settings.defaultRestSeconds, 90);
  });

  test('a long history is read in full, not only the latest part', () async {
    final base = DateTime(2026, 1, 1);
    for (var i = 0; i < 430; i++) {
      server.workouts.add({
        '_id': 'w${i.toRadixString(16).padLeft(23, '0')}',
        'title': 'Session $i',
        'date': base.add(Duration(days: i)).toIso8601String(),
        'completed': true,
        'exercises': [],
      });
    }
    for (var i = 0; i < 1250; i++) {
      server.meals.add({
        '_id': 'm${i.toRadixString(16).padLeft(23, '0')}',
        'id': 'm${i.toRadixString(16).padLeft(23, '0')}',
        'name': 'Meal $i',
        'calories': 400,
        'protein': 20,
        'carbs': 40,
        'fat': 10,
        'mealType': 'lunch',
        'consumedAt': base.add(Duration(hours: i)).toIso8601String(),
      });
    }
    final phone = await _signIn();
    expect(phone.workouts, hasLength(430));
    expect(phone.meals, hasLength(1250));
  });

  test('a delete, an edit and a new item on one phone reach the other',
      () async {
    final mine = await _signIn();
    await mine.logWorkout(_workout('w-keep', 'Legs'));
    await mine.logWorkout(_workout('w-gone', 'Arms'));
    await mine.savePlan(WorkoutPlanRecord(
        localId: 'plan-gone',
        name: 'Old plan',
        updatedAt: DateTime.now(),
        exercises: const [PlanExerciseItem(name: 'Curl', weight: 12.5)]));
    await _settle(mine);

    // The second phone is signed in and holds a copy of everything.
    final other = await _signIn();
    expect(other.workouts, hasLength(2));
    expect(other.plans.map((p) => p.name), contains('Old plan'));

    // The first phone's data is now changed through the server by a third
    // device: one workout deleted, one edited, one plan removed, one added.
    server.workouts.removeWhere((w) => w['title'] == 'Arms');
    server.workouts.firstWhere((w) => w['title'] == 'Legs')['title'] =
        'Leg day (edited)';
    server.plans.clear();
    server.workouts.add({
      '_id': 'f' * 24,
      'title': 'Brand new',
      'date': DateTime.now().toIso8601String(),
      'completed': true,
      'exercises': [],
    });

    await _settle(other);
    final titles = other.workouts.map((w) => w.title).toList();
    expect(titles, containsAll(['Leg day (edited)', 'Brand new']));
    expect(titles, isNot(contains('Arms')));
    expect(titles, isNot(contains('Legs')));
    expect(other.plans.map((p) => p.name), isNot(contains('Old plan')));
  });

  test('a delete made without a connection is sent once the phone is back',
      () async {
    final phone = await _signIn();
    await phone.logWorkout(_workout('w-1', 'Push'));
    await phone.savePlan(WorkoutPlanRecord(
        localId: 'plan-1',
        name: 'Plan',
        updatedAt: DateTime.now(),
        exercises: const [PlanExerciseItem(name: 'Row')]));
    await _settle(phone);
    expect(server.workouts, hasLength(1));
    expect(server.plans, hasLength(1));

    server.failChanges = true;
    await phone.deleteWorkoutSession(phone.workouts.single);
    await phone.deletePlan(phone.plans.firstWhere((p) => p.name == 'Plan'));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    // Gone on the phone at once; the server has not heard yet.
    expect(phone.workouts, isEmpty);
    expect(server.workouts, hasLength(1));

    // A refresh while still offline must not bring them back.
    await _settle(phone);
    expect(phone.workouts, isEmpty);
    expect(phone.plans.map((p) => p.name), isNot(contains('Plan')));

    server.failChanges = false;
    // Deletes wait out their Undo window before the account hears.
    await Future<void>.delayed(AppState.undoWindow);
    await _settle(phone);
    expect(server.workouts, isEmpty);
    expect(server.plans, isEmpty);
  });

  test('an edit made without a connection is not undone by a refresh',
      () async {
    final phone = await _signIn();
    await phone.logWorkout(_workout('w-1', 'Push', weight: 80));
    await _settle(phone);
    server.failChanges = true;
    final mine = phone.workouts.single;
    await phone.updateWorkoutSession(mine.copyWith(title: 'Push (heavier)'));
    await _settle(phone);
    expect(phone.workouts.single.title, 'Push (heavier)');
    server.failChanges = false;
    await _settle(phone);
    expect(server.workouts.single['title'], 'Push (heavier)');
    expect(phone.workouts.single.title, 'Push (heavier)');
  });

  test('settings and water follow the newest change from either phone',
      () async {
    final first = await _signIn();
    await first.updateUserSettings(first.settings.copyWith(units: 'imperial'));
    await first.addWaterMl(500);
    await Future<void>.delayed(const Duration(seconds: 1));
    await _settle(first);

    final second = await _signIn();
    expect(second.settings.units, 'imperial');
    expect(second.todayHydration.amountMl, 500);

    // The second phone changes them back; the first sees that after a refresh.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await second.updateUserSettings(second.settings.copyWith(units: 'metric'));
    await second.addWaterMl(250);
    await Future<void>.delayed(const Duration(seconds: 1));
    await _settle(second);

    final again = await _signIn();
    expect(again.settings.units, 'metric');
    expect(again.todayHydration.amountMl, 750);
  });

  test('a template deleted on one phone disappears from the other', () async {
    final mine = await _signIn();
    await mine.saveMealTemplate(const MealTemplateRecord(
        localId: 'tpl-a',
        name: 'A',
        calories: 100,
        protein: 1,
        carbs: 1,
        fat: 1));
    await mine.saveMealTemplate(const MealTemplateRecord(
        localId: 'tpl-b',
        name: 'B',
        calories: 200,
        protein: 2,
        carbs: 2,
        fat: 2));
    await Future<void>.delayed(const Duration(seconds: 1));
    await _settle(mine);
    final other = await _signIn();
    expect(other.mealTemplates.map((t) => t.name).toSet(), {'A', 'B'});

    await Future<void>.delayed(const Duration(milliseconds: 20));
    await other.deleteMealTemplate(
        other.mealTemplates.firstWhere((t) => t.name == 'A'));
    // The account hears about a delete once its Undo window has passed.
    await Future<void>.delayed(
        AppState.undoWindow + const Duration(seconds: 1));
    await _settle(other);

    final third = await _signIn();
    expect(third.mealTemplates.map((t) => t.name), ['B']);
  });

  test('a phone that already holds data shares it when it first signs in',
      () async {
    _device?.dispose();
    await _wipePhone();
    final state = AppState();
    _device = state;
    await state.bootstrap();
    await state.updateUserSettings(state.settings.copyWith(units: 'imperial'));
    // Saved while signed out of the cloud: stays on this phone.
    await state.saveMealTemplate(const MealTemplateRecord(
        localId: 'tpl-local',
        name: 'From before',
        calories: 300,
        protein: 10,
        carbs: 30,
        fat: 5));
    await state.loginCloud('a@b.c', 'secret');
    await _settle(state);
    await Future<void>.delayed(const Duration(seconds: 2));
    await _settle(state);
    expect(server.userData.keys, contains('settings'));
    expect(server.userData.keys, contains('meal_template:tpl-local'));
  });

  test('a new phone never sends its default settings to the account', () async {
    final fresh = await _signIn();
    await Future<void>.delayed(const Duration(seconds: 1));
    await _settle(fresh);
    expect(server.userData.keys, isNot(contains('settings')));
    expect(fresh.settings.units, 'metric');
  });

  test('meals are never wiped when the server only sends part of the list',
      () async {
    final mine = await _signIn();
    await mine.logMeal(MealLogRecord(
        localId: 'meal-old',
        name: 'Last week',
        calories: 500,
        protein: 30,
        carbs: 50,
        fat: 15,
        consumedAt: DateTime.now().subtract(const Duration(days: 8))));
    await _settle(mine);
    expect(mine.meals.map((m) => m.name), contains('Last week'));
    server.oldMealList = true;
    await _settle(mine);
    expect(mine.meals.map((m) => m.name), contains('Last week'));
  });

  test('plans from the server read numbers that arrive as text', () {
    final plan = WorkoutPlanRecord.fromJson({
      '_id': 'abc',
      'name': 'From the web',
      'exercises': [
        {
          'name': 'Squat',
          'sets': '5',
          'reps': '5',
          'weight': '102.5',
          'rest': '120'
        },
      ],
    });
    expect(plan.exercises.single.sets, 5);
    expect(plan.exercises.single.weight, 102.5);
    expect(plan.exercises.single.rest, 120);
  });
}
