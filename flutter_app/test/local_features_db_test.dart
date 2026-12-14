import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grindx_app/services/local_db.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

void main() {
  test(
      'v9 data survives v11 and feature data is transactional and account scoped',
      () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final folder =
        await Directory.systemTemp.createTemp('grindx-local-features-');
    await databaseFactory.setDatabasesPath(folder.path);
    final file = path.join(folder.path, 'grindx_offline_v1.db');
    final legacy = await databaseFactory.openDatabase(file,
        options: OpenDatabaseOptions(
            version: 9,
            onCreate: (db, _) async {
              await db.execute(
                  'CREATE TABLE kv_store (k TEXT PRIMARY KEY, v TEXT)');
              await db
                  .insert('kv_store', {'k': 'untouched', 'v': 'legacy value'});
            }));
    await legacy.close();
    final store = LocalDb.instance;
    final database = await store.db;
    addTearDown(() async {
      await database.close();
      await folder.delete(recursive: true);
    });
    expect(await database.getVersion(), 11);
    expect((await database.query('kv_store')).single['v'], 'legacy value');
    await Future.wait([
      store.updateFeatureData('alice', 'journey', (_) => 1),
      store.updateFeatureData(
          'alice', 'journey', (current) => (current as int) + 1),
    ]);
    await store.updateFeatureData('bob', 'journey', (_) => 3);
    expect(await store.featureData('alice'), {'journey': 2});
    expect(await store.featureData('bob'), {'journey': 3});
    await store.deleteFeatureData('alice');
    expect(await store.featureData('alice'), isEmpty);
    expect(await store.featureData('bob'), {'journey': 3});
  });
}
