import 'customer.dart';
import 'customer_list_item.dart';

class CustomerDetail {
  const CustomerDetail({
    required this.customer,
    required this.summary,
    required this.sales,
    required this.payments,
  });

  final Customer customer;
  final CustomerListItem summary;
  final List<CustomerSaleHistoryItem> sales;
  final List<CustomerPaymentHistoryItem> payments;
}

class CustomerSaleHistoryItem {
  const CustomerSaleHistoryItem({
    required this.saleId,
    required this.productNameSnapshot,
    required this.quantity,
    required this.unitPrice,
    required this.total,
    required this.paidAmount,
    required this.remainingAmount,
    required this.paymentStatus,
    required this.soldAtMs,
    required this.status,
  });

  final int saleId;
  final String productNameSnapshot;
  final int quantity;
  final int unitPrice;
  final int total;
  final int paidAmount;
  final int remainingAmount;
  final String paymentStatus;
  final int soldAtMs;
  final String status;

  bool get isCancelled => status == 'cancelled';
}

class CustomerPaymentHistoryItem {
  const CustomerPaymentHistoryItem({
    required this.paymentId,
    required this.amount,
    required this.paidAtMs,
    required this.status,
    this.note,
    this.voidReason,
  });

  final int paymentId;
  final int amount;
  final int paidAtMs;
  final String? note;
  final String status;
  final String? voidReason;

  bool get isVoided => status == 'voided';
}
