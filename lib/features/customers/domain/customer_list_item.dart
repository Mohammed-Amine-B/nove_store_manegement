import 'customer.dart';

class CustomerListItem {
  const CustomerListItem({
    required this.customer,
    required this.outstandingDebt,
    required this.totalPaid,
    required this.salesCount,
    this.lastSaleAtMs,
  });

  final Customer customer;
  final int outstandingDebt;
  final int totalPaid;
  final int salesCount;
  final int? lastSaleAtMs;

  bool get hasDebt => outstandingDebt > 0;
}
