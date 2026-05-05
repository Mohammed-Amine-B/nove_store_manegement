import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/features/categories/domain/category.dart';
import 'package:nove_store_manegement/features/categories/domain/category_repository.dart';
import 'package:nove_store_manegement/features/categories/presentation/cubit/category_cubit.dart';
import 'package:nove_store_manegement/features/categories/presentation/cubit/category_state.dart';

void main() {
  test('loads categories', () async {
    final repository = _FakeCategoryRepository([
      _category(id: 1, name: 'Drinks'),
    ]);
    final cubit = CategoryCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.loadCategories();

    final state = cubit.state;
    expect(state, isA<CategoryLoaded>());
    expect((state as CategoryLoaded).categories.single.name, 'Drinks');
  });

  test('emits readable error when delete is blocked', () async {
    final repository = _FakeCategoryRepository([
      _category(id: 1, name: 'Drinks', productsCount: 2),
    ]);
    final cubit = CategoryCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.loadCategories();
    await cubit.deleteCategory(1);

    final state = cubit.state;
    expect(state, isA<CategoryError>());
    expect(
      (state as CategoryError).message,
      'Category is used by products and cannot be deleted.',
    );
    expect(state.categories.single.name, 'Drinks');
  });
}

Category _category({
  required int id,
  required String name,
  int productsCount = 0,
}) {
  return Category(
    id: id,
    name: name,
    createdAtMs: 1,
    updatedAtMs: 1,
    productsCount: productsCount,
  );
}

class _FakeCategoryRepository implements CategoryRepository {
  _FakeCategoryRepository(this.categories);

  final List<Category> categories;

  @override
  Future<bool> canDeleteCategory(int categoryId) async {
    return await getProductsCountForCategory(categoryId) == 0;
  }

  @override
  Future<Category> createCategory(CategoryInput input) {
    throw UnimplementedError();
  }

  @override
  Future<bool> deleteCategoryIfUnused(int categoryId) async {
    if (!await canDeleteCategory(categoryId)) {
      return false;
    }
    categories.removeWhere((category) => category.id == categoryId);
    return true;
  }

  @override
  Future<List<Category>> getCategories() async => categories;

  @override
  Future<int> getProductsCountForCategory(int categoryId) async {
    return categories
        .firstWhere((category) => category.id == categoryId)
        .productsCount;
  }

  @override
  Future<List<Category>> searchCategories(String query) async {
    return categories
        .where(
          (category) =>
              category.name.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
  }

  @override
  Future<Category> updateCategory({
    required int categoryId,
    required CategoryInput input,
  }) {
    throw UnimplementedError();
  }
}
