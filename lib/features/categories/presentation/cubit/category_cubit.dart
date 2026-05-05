import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/category.dart';
import '../../domain/category_repository.dart';
import 'category_state.dart';

class CategoryCubit extends Cubit<CategoryState> {
  CategoryCubit({required CategoryRepository repository})
    : _repository = repository,
      super(const CategoryInitial());

  final CategoryRepository _repository;
  String _lastSearchQuery = '';

  Future<void> loadCategories() async {
    emit(const CategoryLoading());
    await _loadWithQuery(_lastSearchQuery);
  }

  Future<void> searchCategories(String query) async {
    _lastSearchQuery = query;
    emit(const CategoryLoading());
    await _loadWithQuery(query);
  }

  Future<void> createCategory(String name) async {
    await _runMutation(
      action: () async {
        await _repository.createCategory(CategoryInput(name: name));
      },
      successMessage: 'Category created.',
    );
  }

  Future<void> updateCategory({
    required int categoryId,
    required String name,
  }) async {
    await _runMutation(
      action: () async {
        await _repository.updateCategory(
          categoryId: categoryId,
          input: CategoryInput(name: name),
        );
      },
      successMessage: 'Category updated.',
    );
  }

  Future<void> deleteCategory(int categoryId) async {
    await _runMutation(
      action: () async {
        final deleted = await _repository.deleteCategoryIfUnused(categoryId);
        if (!deleted) {
          throw const CategoryFailure(
            'Category is used by products and cannot be deleted.',
          );
        }
      },
      successMessage: 'Category deleted.',
    );
  }

  Future<void> _loadWithQuery(String query, {String? message}) async {
    try {
      final categories = query.trim().isEmpty
          ? await _repository.getCategories()
          : await _repository.searchCategories(query);
      emit(CategoryLoaded(categories: categories, message: message));
    } on CategoryFailure catch (error) {
      emit(CategoryError(message: error.message));
    } catch (_) {
      emit(const CategoryError(message: 'Could not load categories.'));
    }
  }

  Future<void> _runMutation({
    required Future<void> Function() action,
    required String successMessage,
  }) async {
    final previousCategories = switch (state) {
      CategoryLoaded(:final categories) => categories,
      CategoryError(:final categories) => categories,
      _ => const <Category>[],
    };

    try {
      await action();
      await _loadWithQuery(_lastSearchQuery, message: successMessage);
    } on CategoryFailure catch (error) {
      emit(
        CategoryError(message: error.message, categories: previousCategories),
      );
    } catch (_) {
      emit(
        CategoryError(
          message: 'Category operation failed.',
          categories: previousCategories,
        ),
      );
    }
  }
}
