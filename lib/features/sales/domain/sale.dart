import 'sale_item.dart';

enum SalePaymentStatus { paid, partial, unpaid }

enum SaleStatus { active, cancelled }

// TODO: Rename legacy *_minor money fields in a future migration cleanup.
// For MVP these values are stored as whole DA units, not centimes.
class Sale {
  const Sale({
    required this.id,
    required this.soldAtMs,
    required this.totalAmountMinor,
    required this.paidAmountMinor,
    required this.remainingAmountMinor,
    required this.paymentStatus,
    required this.status,
    required this.createdAtMs,
    required this.updatedAtMs,
    required this.item,
    this.customerId,
    this.cancelReason,
    this.cancelledAtMs,
  });

  final int id;
  final int? customerId;
  final int soldAtMs;
  final int totalAmountMinor;
  final int paidAmountMinor;
  final int remainingAmountMinor;
  final SalePaymentStatus paymentStatus;
  final SaleStatus status;
  final String? cancelReason;
  final int? cancelledAtMs;
  final int createdAtMs;
  final int updatedAtMs;
  final SaleItem item;
}
