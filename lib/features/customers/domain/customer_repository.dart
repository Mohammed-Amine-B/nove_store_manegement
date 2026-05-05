import 'customer.dart';
import 'customer_detail.dart';
import 'customer_filters.dart';
import 'customer_list_item.dart';
import 'customer_payment_request.dart';

abstract class CustomerRepository {
  Future<List<CustomerListItem>> getCustomers({
    CustomerFilters filters = const CustomerFilters(),
  });

  Future<List<CustomerListItem>> searchCustomers(String query);

  Future<Customer> getCustomerById(int customerId);

  Future<CustomerListItem> getCustomerSummary(int customerId);

  Future<CustomerDetail> getCustomerDetail(int customerId);

  Future<List<CustomerSaleHistoryItem>> getCustomerSales(int customerId);

  Future<List<CustomerPaymentHistoryItem>> getCustomerPayments(int customerId);

  Future<void> recordCustomerPayment(CustomerPaymentRequest request);

  Future<Customer> createCustomer(CustomerInput input);

  Future<Customer> updateCustomer({
    required int customerId,
    required CustomerInput input,
  });

  Future<Customer> deactivateCustomer(int customerId);

  Future<Customer> activateCustomer(int customerId);

  Future<bool> canHardDeleteCustomer(int customerId);

  Future<bool> deleteCustomerIfSafe(int customerId);
}

class CustomerFailure implements Exception {
  const CustomerFailure(this.message);

  final String message;

  @override
  String toString() => message;
}
