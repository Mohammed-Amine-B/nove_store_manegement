import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../core/database/sqlite_database_service.dart';
import '../domain/category.dart';
import '../domain/category_repository.dart';

class SqliteCategoryRepository implements CategoryRepository {
  const SqliteCategoryRepository({
    required SqliteDatabaseService databaseService,
  }) : _databaseService = databaseService;

  final SqliteDatabaseService _databaseService;

  @override
  Future<List<Category>> getCategories() async {
    final db = await _databaseService.open();
    final rows = await db.rawQuery(_categoryListQuery);
    return rows.map(_categoryFromRow).toList();
  }

  @override
  Future<List<Category>> searchCategories(String query) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) {
      return getCategories();
    }

    final db = await _databaseService.open();
    final rows = await db.rawQuery(_categoryListQueryWithSearch, [
      '%$trimmedQuery%',
    ]);
    return rows.map(_categoryFromRow).toList();
  }

  @override
  Future<Category> createCategory(CategoryInput input) async {
    final name = _validatedName(input);
    final nowMs = _nowMs();
    final db = await _databaseService.open();

    try {
      final id = await db.insert('categories', {
        'name': name,
        'created_at_ms': nowMs,
        'updated_at_ms': nowMs,
      });
      return _getCategoryById(id);
    } on DatabaseException catch (error) {
      throw _categoryFailureFromDatabaseException(error);
    }
  }

  @override
  Future<Category> updateCategory({
    required int categoryId,
    required CategoryInput input,
  }) async {
    final name = _validatedName(input);
    final db = await _databaseService.open();

    try {
      final updatedCount = await db.update(
        'categories',
        {'name': name, 'updated_at_ms': _nowMs()},
        where: 'category_id = ?',
        whereArgs: [categoryId],
      );

      if (updatedCount == 0) {
        throw const CategoryFailure('Category was not found.');
      }

      return _getCategoryById(categoryId);
    } on DatabaseException catch (error) {
      throw _categoryFailureFromDatabaseException(error);
    }
  }

  @override
  Future<int> getProductsCountForCategory(int categoryId) async {
    final db = await _databaseService.open();
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS products_count FROM products WHERE category_id = ?',
      [categoryId],
    );
    return rows.first['products_count'] as int;
  }

  @override
  Future<bool> canDeleteCategory(int categoryId) async {
    final productsCount = await getProductsCountForCategory(categoryId);
    return productsCount == 0;
  }

  @override
  Future<bool> deleteCategoryIfUnused(int categoryId) async {
    final db = await _databaseService.open();
    final canDelete = await canDeleteCategory(categoryId);
    if (!canDelete) {
      return false;
    }

    final deletedCount = await db.delete(
      'categories',
      where: 'category_id = ?',
      whereArgs: [categoryId],
    );
    return deletedCount > 0;
  }

  Future<Category> _getCategoryById(int categoryId) async {
    final db = await _databaseService.open();
    final rows = await db.rawQuery(_categoryListQueryById, [categoryId]);
    if (rows.isEmpty) {
      throw const CategoryFailure('Category was not found.');
    }
    return _categoryFromRow(rows.first);
  }

  String _validatedName(CategoryInput input) {
    final name = input.trimmedName;
    if (name.isEmpty) {
      throw const CategoryFailure('Category name is required.');
    }
    return name;
  }

  CategoryFailure _categoryFailureFromDatabaseException(
    DatabaseException error,
  ) {
    final message = error.toString().toLowerCase();
    if (message.contains('idx_categories_name_unique') ||
        message.contains('unique constraint')) {
      return const CategoryFailure('Category name already exists.');
    }
    return const CategoryFailure('Could not save category.');
  }

  int _nowMs() => DateTime.now().toUtc().millisecondsSinceEpoch;

  Category _categoryFromRow(Map<String, Object?> row) {
    return Category(
      id: row['category_id'] as int,
      name: row['name'] as String,
      createdAtMs: row['created_at_ms'] as int,
      updatedAtMs: row['updated_at_ms'] as int,
      productsCount: row['products_count'] as int,
    );
  }
}

const _categorySelectColumns = '''
  c.category_id,
  c.name,
  c.created_at_ms,
  c.updated_at_ms,
  COUNT(p.product_id) AS products_count
''';

const _categoryListQuery =
    '''
  SELECT $_categorySelectColumns
  FROM categories c
  LEFT JOIN products p ON p.category_id = c.category_id
  GROUP BY c.category_id
  ORDER BY c.name COLLATE NOCASE ASC
''';

const _categoryListQueryWithSearch =
    '''
  SELECT $_categorySelectColumns
  FROM categories c
  LEFT JOIN products p ON p.category_id = c.category_id
  WHERE c.name LIKE ? COLLATE NOCASE
  GROUP BY c.category_id
  ORDER BY c.name COLLATE NOCASE ASC
''';

const _categoryListQueryById =
    '''
  SELECT $_categorySelectColumns
  FROM categories c
  LEFT JOIN products p ON p.category_id = c.category_id
  WHERE c.category_id = ?
  GROUP BY c.category_id
''';
