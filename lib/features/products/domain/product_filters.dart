enum ProductStockStatusFilter { all, inStock, lowStock, outOfStock }

enum ProductActiveStatusFilter { all, active, inactive }

class ProductFilters {
  const ProductFilters({
    this.nameQuery,
    this.barcodeQuery,
    this.categoryId,
    this.sellingPriceMinMinor,
    this.sellingPriceMaxMinor,
    this.purchasePriceMinMinor,
    this.purchasePriceMaxMinor,
    this.quantityMin,
    this.quantityMax,
    this.stockStatus = ProductStockStatusFilter.all,
    this.activeStatus = ProductActiveStatusFilter.all,
  });

  final String? nameQuery;
  final String? barcodeQuery;
  final int? categoryId;
  final int? sellingPriceMinMinor;
  final int? sellingPriceMaxMinor;
  final int? purchasePriceMinMinor;
  final int? purchasePriceMaxMinor;
  final int? quantityMin;
  final int? quantityMax;
  final ProductStockStatusFilter stockStatus;
  final ProductActiveStatusFilter activeStatus;

  ProductFilters copyWith({
    String? nameQuery,
    String? barcodeQuery,
    int? categoryId,
    int? sellingPriceMinMinor,
    int? sellingPriceMaxMinor,
    int? purchasePriceMinMinor,
    int? purchasePriceMaxMinor,
    int? quantityMin,
    int? quantityMax,
    ProductStockStatusFilter? stockStatus,
    ProductActiveStatusFilter? activeStatus,
  }) {
    return ProductFilters(
      nameQuery: nameQuery ?? this.nameQuery,
      barcodeQuery: barcodeQuery ?? this.barcodeQuery,
      categoryId: categoryId ?? this.categoryId,
      sellingPriceMinMinor: sellingPriceMinMinor ?? this.sellingPriceMinMinor,
      sellingPriceMaxMinor: sellingPriceMaxMinor ?? this.sellingPriceMaxMinor,
      purchasePriceMinMinor:
          purchasePriceMinMinor ?? this.purchasePriceMinMinor,
      purchasePriceMaxMinor:
          purchasePriceMaxMinor ?? this.purchasePriceMaxMinor,
      quantityMin: quantityMin ?? this.quantityMin,
      quantityMax: quantityMax ?? this.quantityMax,
      stockStatus: stockStatus ?? this.stockStatus,
      activeStatus: activeStatus ?? this.activeStatus,
    );
  }
}
