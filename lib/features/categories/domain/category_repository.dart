import 'category.dart';

abstract class CategoryRepository {
  Future<List<Category>> getCategories();

  Future<List<Category>> searchCategories(String query);

  Future<Category> createCategory(CategoryInput input);

  Future<Category> updateCategory({
    required int categoryId,
    required CategoryInput input,
  });

  Future<int> getProductsCountForCategory(int categoryId);

  Future<bool> canDeleteCategory(int categoryId);

  Future<bool> deleteCategoryIfUnused(int categoryId);
}

class CategoryFailure implements Exception {
  const CategoryFailure(this.message);

  final String message;

  @override
  String toString() => message;
}
