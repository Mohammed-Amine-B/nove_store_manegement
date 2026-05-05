class AddArchiveSaleRequest {
  const AddArchiveSaleRequest({
    required this.productId,
    required this.quantity,
    required this.unitPriceMinor,
    required this.soldAtMs,
  });

  final int productId;
  final int quantity;
  final int unitPriceMinor;
  final int soldAtMs;
}

class EditArchivedSaleRequest {
  const EditArchivedSaleRequest({
    required this.saleId,
    required this.quantity,
    required this.unitPriceMinor,
  });

  final int saleId;
  final int quantity;
  final int unitPriceMinor;
}

class CancelArchivedSaleRequest {
  const CancelArchivedSaleRequest({
    required this.saleId,
    required this.reason,
    this.cancelledAtMs,
  });

  final int saleId;
  final String reason;
  final int? cancelledAtMs;
}
