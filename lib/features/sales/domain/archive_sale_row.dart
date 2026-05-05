import 'sale.dart';

class ArchiveSaleRow {
  const ArchiveSaleRow({
    required this.saleId,
    required this.productNameSnapshot,
    required this.categoryNameSnapshot,
    required this.quantitySold,
    required this.unitPriceSnapshotMinor,
    required this.totalAmountMinor,
    required this.soldAtMs,
    required this.customerDisplayName,
    required this.status,
    this.barcode,
  });

  final int saleId;
  final String productNameSnapshot;
  final String categoryNameSnapshot;
  final String? barcode;
  final int quantitySold;
  final int unitPriceSnapshotMinor;
  final int totalAmountMinor;
  final int soldAtMs;
  final String customerDisplayName;
  final SaleStatus status;
}
