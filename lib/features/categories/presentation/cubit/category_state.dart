import '../../domain/category.dart';

sealed class CategoryState {
  const CategoryState();
}

class CategoryInitial extends CategoryState {
  const CategoryInitial();
}

class CategoryLoading extends CategoryState {
  const CategoryLoading();
}

class CategoryLoaded extends CategoryState {
  const CategoryLoaded({required this.categories, this.message});

  final List<Category> categories;
  final String? message;
}

class CategoryError extends CategoryState {
  const CategoryError({required this.message, this.categories = const []});

  final String message;
  final List<Category> categories;
}
