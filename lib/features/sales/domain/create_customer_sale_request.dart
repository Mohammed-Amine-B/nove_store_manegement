// TODO: Rename legacy *_minor money fields in a future migration cleanup.
// For MVP these values are stored as whole DA units, not centimes.
class CreateCustomerSaleRequest {
  const CreateCustomerSaleRequest({
    required this.customerId,
    required this.productId,
    required this.quantity,
    required this.unitPriceMinor,
    required this.paidAmountMinor,
    this.soldAtMs,
  });

  final int customerId;
  final int productId;
  final int quantity;
  final int unitPriceMinor;
  final int paidAmountMinor;
  final int? soldAtMs;
}
