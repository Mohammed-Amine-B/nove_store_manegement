class CustomerPaymentRequest {
  const CustomerPaymentRequest({
    required this.customerId,
    required this.amount,
    required this.paidAtMs,
    this.note,
  });

  final int customerId;

  /// Whole DA units, even though DB column is named amount_minor.
  final int amount;

  /// UTC milliseconds.
  final int paidAtMs;

  final String? note;

  String? get normalizedNote {
    final trimmed = note?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }
}