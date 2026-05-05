import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/core/database/sqlite_database_service.dart';
import 'package:nove_store_manegement/core/storage/app_paths.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDirectory;
  late SqliteDatabaseService service;

  setUp(() async {
    sqfliteFfiInit();
    tempDirectory = await Directory.systemTemp.createTemp('nove_db_test_');
    service = SqliteDatabaseService(
      appPathService: AppPathService(
        documentsDirectory: () async => tempDirectory,
      ),
      databaseFactory: databaseFactoryFfi,
    );
  });

  tearDown(() async {
    await service.close();
    await tempDirectory.delete(recursive: true);
  });

  test(
    'opens database, applies v1 migration, and creates settings row',
    () async {
      final database = await service.open();

      final userVersion = await database.rawQuery('PRAGMA user_version');
      expect(userVersion.first.values.first, 1);

      final foreignKeys = await database.rawQuery('PRAGMA foreign_keys');
      expect(foreignKeys.first.values.first, 1);

      final tables = await database.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final tableNames = tables.map((row) => row['name']).toSet();
      expect(
        tableNames,
        containsAll({
          'categories',
          'products',
          'customers',
          'sales',
          'sale_items',
          'customer_payments',
          'settings',
        }),
      );

      final settingsRows = await database.query('settings');
      expect(settingsRows, hasLength(1));
      expect(settingsRows.first['settings_id'], 1);
      expect(settingsRows.first['currency_symbol'], 'DA');
      expect(settingsRows.first['default_low_stock_threshold'], 5);
    },
  );
}
