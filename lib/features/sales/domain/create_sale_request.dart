class CreateSaleRequest {
  const CreateSaleRequest({
    required this.productId,
    required this.quantity,
    required this.unitPriceMinor,
    this.soldAtMs,
  });

  final int productId;
  final int quantity;
  final int unitPriceMinor;
  final int? soldAtMs;
}
