import 'package:sqflite_common_ffi/sqflite_ffi.dart';

abstract class DatabaseMigration {
  const DatabaseMigration();

  int get version;

  Future<void> apply(DatabaseExecutor db);
}
