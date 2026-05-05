enum ProductStockStatus { inStock, lowStock, outOfStock }

// TODO: Rename legacy *_minor money fields in a future migration cleanup.
// For MVP these values are stored as whole DA units, not centimes.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.categoryName,
    required this.sellingPriceMinor,
    required this.quantity,
    required this.isActive,
    required this.createdAtMs,
    required this.updatedAtMs,
    required this.stockStatus,
    this.barcode,
    this.purchasePriceMinor,
    this.imagePath,
  });

  final int id;
  final String name;
  final int categoryId;
  final String categoryName;
  final String? barcode;
  final int? purchasePriceMinor;
  final int sellingPriceMinor;
  final int quantity;
  final String? imagePath;
  final bool isActive;
  final int createdAtMs;
  final int updatedAtMs;
  final ProductStockStatus stockStatus;
}

class ProductInput {
  const ProductInput({
    required this.name,
    required this.categoryId,
    required this.sellingPriceMinor,
    required this.quantity,
    this.barcode,
    this.purchasePriceMinor,
    this.imagePath,
    this.isActive = true,
  });

  final String name;
  final int categoryId;
  final String? barcode;
  final int? purchasePriceMinor;
  final int sellingPriceMinor;
  final int quantity;
  final String? imagePath;
  final bool isActive;

  String get trimmedName => name.trim();

  String? get normalizedBarcode {
    final trimmedBarcode = barcode?.trim();
    if (trimmedBarcode == null || trimmedBarcode.isEmpty) {
      return null;
    }
    return trimmedBarcode;
  }

  String? get normalizedImagePath {
    final trimmedImagePath = imagePath?.trim();
    if (trimmedImagePath == null || trimmedImagePath.isEmpty) {
      return null;
    }
    return trimmedImagePath;
  }
}
