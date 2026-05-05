import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../storage/app_paths.dart';
import 'database_migration.dart';
import 'migration_v1.dart';

class SqliteDatabaseService {
  SqliteDatabaseService({
    required AppPathService appPathService,
    List<DatabaseMigration> migrations = const [MigrationV1()],
    DatabaseFactory? databaseFactory,
  }) : _appPathService = appPathService,
       _migrations = List.unmodifiable(migrations),
       _databaseFactory = databaseFactory;

  final AppPathService _appPathService;
  final List<DatabaseMigration> _migrations;
  final DatabaseFactory? _databaseFactory;

  Database? _database;

  Future<Database> open() async {
    final existingDatabase = _database;
    if (existingDatabase != null && existingDatabase.isOpen) {
      return existingDatabase;
    }

    sqfliteFfiInit();
    final paths = await _appPathService.ensureAppPaths();
    final factory = _databaseFactory ?? databaseFactoryFfi;
    final database = await factory.openDatabase(
      paths.databasePath,
      options: OpenDatabaseOptions(onConfigure: _configureDatabase),
    );

    await _runMigrations(database);
    _database = database;
    return database;
  }

  Future<void> close() async {
    final database = _database;
    _database = null;
    if (database != null && database.isOpen) {
      await database.close();
    }
  }

  Future<void> _configureDatabase(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _runMigrations(Database db) async {
    final currentVersion = await _readUserVersion(db);
    final pendingMigrations =
        _migrations
            .where((migration) => migration.version > currentVersion)
            .toList()
          ..sort((a, b) => a.version.compareTo(b.version));

    for (final migration in pendingMigrations) {
      await db.transaction((txn) async {
        await migration.apply(txn);
        await txn.execute('PRAGMA user_version = ${migration.version}');
      });
    }
  }

  Future<int> _readUserVersion(Database db) async {
    final rows = await db.rawQuery('PRAGMA user_version');
    return rows.first.values.first as int;
  }
}
