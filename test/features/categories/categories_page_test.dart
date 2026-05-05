import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/features/categories/domain/category.dart';
import 'package:nove_store_manegement/features/categories/domain/category_repository.dart';
import 'package:nove_store_manegement/features/categories/presentation/categories_page.dart';
import 'package:nove_store_manegement/features/categories/presentation/cubit/category_cubit.dart';

void main() {
  testWidgets('shows empty-name validation in add dialog', (tester) async {
    await tester.pumpCategoriesPage(_FakeCategoryRepository());

    await tester.tap(find.text('Add Category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Category'));
    await tester.pumpAndSettle();

    expect(find.text('Category name is required.'), findsOneWidget);
  });

  testWidgets('creates a category and refreshes the list', (tester) async {
    final repository = _FakeCategoryRepository();
    await tester.pumpCategoriesPage(repository);

    await tester.tap(find.text('Add Category'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'e.g. Frozen Foods'),
      'Frozen Foods',
    );
    await tester.tap(find.text('Save Category'));
    await tester.pumpAndSettle();

    expect(find.text('Frozen Foods'), findsOneWidget);
    expect(repository.categories.single.name, 'Frozen Foods');
  });

  testWidgets('used category delete shows cannot delete dialog', (
    tester,
  ) async {
    final repository = _FakeCategoryRepository([
      _category(id: 1, name: 'Drinks', productsCount: 3),
    ]);
    await tester.pumpCategoriesPage(repository);

    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pumpAndSettle();

    expect(find.text('Cannot Delete Category'), findsOneWidget);
    expect(
      find.text(
        'This category is used by products. Move or edit those products before deleting the category.',
      ),
      findsOneWidget,
    );
  });
}

extension on WidgetTester {
  Future<void> pumpCategoriesPage(_FakeCategoryRepository repository) async {
    view.physicalSize = const Size(1400, 1000);
    view.devicePixelRatio = 1;
    addTearDown(view.resetPhysicalSize);
    addTearDown(view.resetDevicePixelRatio);

    await pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider(
            create: (_) =>
                CategoryCubit(repository: repository)..loadCategories(),
            child: const SingleChildScrollView(
              padding: EdgeInsets.all(24),
              child: CategoriesPage(),
            ),
          ),
        ),
      ),
    );
    await pumpAndSettle();
  }
}

Category _category({
  required int id,
  required String name,
  int productsCount = 0,
}) {
  return Category(
    id: id,
    name: name,
    createdAtMs: 1777852800000,
    updatedAtMs: 1777939200000,
    productsCount: productsCount,
  );
}

class _FakeCategoryRepository implements CategoryRepository {
  _FakeCategoryRepository([List<Category>? categories])
    : categories = [...?categories];

  final List<Category> categories;
  int _nextId = 1;

  @override
  Future<bool> canDeleteCategory(int categoryId) async {
    return await getProductsCountForCategory(categoryId) == 0;
  }

  @override
  Future<Category> createCategory(CategoryInput input) async {
    final name = input.trimmedName;
    if (name.isEmpty) {
      throw const CategoryFailure('Category name is required.');
    }
    if (categories.any(
      (category) => category.name.toLowerCase() == name.toLowerCase(),
    )) {
      throw const CategoryFailure('Category name already exists.');
    }
    final category = _category(id: _nextId++, name: name);
    categories.add(category);
    return category;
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
  }) async {
    final index = categories.indexWhere(
      (category) => category.id == categoryId,
    );
    if (index == -1) {
      throw const CategoryFailure('Category was not found.');
    }
    final updated = _category(id: categoryId, name: input.trimmedName);
    categories[index] = updated;
    return updated;
  }
}
