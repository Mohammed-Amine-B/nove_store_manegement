class Category {
  const Category({
    required this.id,
    required this.name,
    required this.createdAtMs,
    required this.updatedAtMs,
    required this.productsCount,
  });

  final int id;
  final String name;
  final int createdAtMs;
  final int updatedAtMs;
  final int productsCount;

  bool get isUsed => productsCount > 0;
}

class CategoryInput {
  const CategoryInput({required this.name});

  final String name;

  String get trimmedName => name.trim();
}
