// TODO: Rename legacy *_minor money fields in a future migration cleanup.
// For MVP these values are stored as whole DA units, not centimes.
class SaleItem {
  const SaleItem({
    required this.id,
    required this.saleId,
    required this.productId,
    required this.productNameSnapshot,
    required this.categoryNameSnapshot,
    required this.quantitySold,
    required this.unitPriceSnapshotMinor,
    required this.totalAmountMinor,
    this.purchasePriceSnapshotMinor,
    this.productBarcode,
  });

  final int id;
  final int saleId;
  final int productId;
  final String productNameSnapshot;
  final String categoryNameSnapshot;
  final int quantitySold;
  final int unitPriceSnapshotMinor;
  final int? purchasePriceSnapshotMinor;
  final int totalAmountMinor;
  final String? productBarcode;
}
