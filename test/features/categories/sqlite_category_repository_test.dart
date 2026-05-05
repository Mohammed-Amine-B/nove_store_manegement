import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/core/database/sqlite_database_service.dart';
import 'package:nove_store_manegement/core/storage/app_paths.dart';
import 'package:nove_store_manegement/features/categories/data/sqlite_category_repository.dart';
import 'package:nove_store_manegement/features/categories/domain/category.dart';
import 'package:nove_store_manegement/features/categories/domain/category_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDirectory;
  late SqliteDatabaseService databaseService;
  late SqliteCategoryRepository repository;

  setUp(() async {
    sqfliteFfiInit();
    tempDirectory = await Directory.systemTemp.createTemp(
      'nove_categories_test_',
    );
    databaseService = SqliteDatabaseService(
      appPathService: AppPathService(
        documentsDirectory: () async => tempDirectory,
      ),
      databaseFactory: databaseFactoryFfi,
    );
    repository = SqliteCategoryRepository(databaseService: databaseService);
  });

  tearDown(() async {
    await databaseService.close();
    await tempDirectory.delete(recursive: true);
  });

  test('creates category with trimmed name', () async {
    final category = await repository.createCategory(
      const CategoryInput(name: '  Drinks  '),
    );

    expect(category.id, greaterThan(0));
    expect(category.name, 'Drinks');
    expect(category.productsCount, 0);
    expect(category.createdAtMs, greaterThan(0));
    expect(category.updatedAtMs, greaterThan(0));
  });

  test('rejects duplicate category name case-insensitively', () async {
    await repository.createCategory(const CategoryInput(name: 'Drinks'));

    expect(
      () => repository.createCategory(const CategoryInput(name: 'drinks')),
      throwsA(
        isA<CategoryFailure>().having(
          (error) => error.message,
          'message',
          'Category name already exists.',
        ),
      ),
    );
  });

  test('searches categories by name', () async {
    await repository.createCategory(const CategoryInput(name: 'Drinks'));
    await repository.createCategory(const CategoryInput(name: 'Bakery'));
    await repository.createCategory(const CategoryInput(name: 'Dairy'));

    final results = await repository.searchCategories('dr');

    expect(results.map((category) => category.name), ['Drinks']);
  });

  test('deletes unused category', () async {
    final category = await repository.createCategory(
      const CategoryInput(name: 'Seasonal'),
    );

    final deleted = await repository.deleteCategoryIfUnused(category.id);
    final categories = await repository.getCategories();

    expect(deleted, isTrue);
    expect(categories, isEmpty);
  });

  test('blocks deleting category used by products', () async {
    final category = await repository.createCategory(
      const CategoryInput(name: 'Dairy'),
    );
    final db = await databaseService.open();
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.insert('products', {
      'name': 'Milk Pack',
      'category_id': category.id,
      'selling_price_minor': 9500,
      'quantity': 8,
      'is_active': 1,
      'created_at_ms': nowMs,
      'updated_at_ms': nowMs,
    });

    final canDelete = await repository.canDeleteCategory(category.id);
    final deleted = await repository.deleteCategoryIfUnused(category.id);
    final categories = await repository.getCategories();

    expect(canDelete, isFalse);
    expect(deleted, isFalse);
    expect(categories.single.name, 'Dairy');
    expect(categories.single.productsCount, 1);
  });

  test('updates category name', () async {
    final category = await repository.createCategory(
      const CategoryInput(name: 'Seasonal'),
    );

    final updated = await repository.updateCategory(
      categoryId: category.id,
      input: const CategoryInput(name: 'Frozen Foods'),
    );

    expect(updated.name, 'Frozen Foods');
    expect(updated.updatedAtMs, greaterThanOrEqualTo(category.updatedAtMs));
  });

  test('rejects empty category name', () async {
    expect(
      () => repository.createCategory(const CategoryInput(name: '   ')),
      throwsA(
        isA<CategoryFailure>().having(
          (error) => error.message,
          'message',
          'Category name is required.',
        ),
      ),
    );
  });
}
