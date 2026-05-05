import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/features/customers/domain/customer.dart';
import 'package:nove_store_manegement/features/customers/domain/customer_detail.dart';
import 'package:nove_store_manegement/features/customers/domain/customer_filters.dart';
import 'package:nove_store_manegement/features/customers/domain/customer_list_item.dart';
import 'package:nove_store_manegement/features/customers/domain/customer_repository.dart';
import 'package:nove_store_manegement/features/customers/presentation/cubit/customer_cubit.dart';
import 'package:nove_store_manegement/features/customers/presentation/cubit/customer_state.dart';
import 'package:nove_store_manegement/features/customers/domain/customer_payment_request.dart';

void main() {
  test('loads customers', () async {
    final repository = _FakeCustomerRepository([
      _item(id: 1, name: 'Ahmed Benali'),
    ]);
    final cubit = CustomerCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.loadCustomers();

    final state = cubit.state;
    expect(state, isA<CustomerLoaded>());
    expect(
      (state as CustomerLoaded).customers.single.customer.name,
      'Ahmed Benali',
    );
  });

  test('creates customer and reloads list', () async {
    final repository = _FakeCustomerRepository([]);
    final cubit = CustomerCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.loadCustomers();
    await cubit.createCustomer(const CustomerInput(name: 'Fatima Rahmani'));

    final state = cubit.state;
    expect(state, isA<CustomerLoaded>());
    expect((state as CustomerLoaded).message, 'Customer created.');
    expect(state.customers.single.customer.name, 'Fatima Rahmani');
  });

  test('emits readable error when delete is blocked', () async {
    final repository = _FakeCustomerRepository(
      [_item(id: 1, name: 'Ahmed Benali')],
      blockedDeleteIds: {1},
    );
    final cubit = CustomerCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.loadCustomers();
    await cubit.deleteCustomer(1);

    final state = cubit.state;
    expect(state, isA<CustomerError>());
    expect(
      (state as CustomerError).message,
      'Customer has sales or payment history and cannot be deleted.',
    );
    expect(state.customers.single.customer.name, 'Ahmed Benali');
  });

  test('deactivates and activates customer', () async {
    final repository = _FakeCustomerRepository([
      _item(id: 1, name: 'Samira Khelifi'),
    ]);
    final cubit = CustomerCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.loadCustomers();
    await cubit.deactivateCustomer(1);

    var state = cubit.state;
    expect(state, isA<CustomerLoaded>());
    expect((state as CustomerLoaded).message, 'Customer deactivated.');
    expect(state.customers.single.customer.isActive, isFalse);

    await cubit.activateCustomer(1);

    state = cubit.state;
    expect(state, isA<CustomerLoaded>());
    expect((state as CustomerLoaded).message, 'Customer activated.');
    expect(state.customers.single.customer.isActive, isTrue);
  });
}

CustomerListItem _item({
  required int id,
  required String name,
  bool isActive = true,
}) {
  return CustomerListItem(
    customer: Customer(
      id: id,
      name: name,
      isActive: isActive,
      createdAtMs: 1,
      updatedAtMs: 1,
    ),
    outstandingDebt: 0,
    totalPaid: 0,
    salesCount: 0,
  );
}

class _FakeCustomerRepository implements CustomerRepository {
  _FakeCustomerRepository(this.customers, {this.blockedDeleteIds = const {}});

  final List<CustomerListItem> customers;
  final Set<int> blockedDeleteIds;

  @override
  Future<Customer> activateCustomer(int customerId) async {
    return _setActive(customerId, true);
  }

  @override
  Future<bool> canHardDeleteCustomer(int customerId) async {
    return !blockedDeleteIds.contains(customerId);
  }

  @override
Future<void> recordCustomerPayment(CustomerPaymentRequest request) async {}

  @override
  Future<Customer> createCustomer(CustomerInput input) async {
    final customer = Customer(
      id: customers.length + 1,
      name: input.trimmedName,
      phone: input.normalizedPhone,
      note: input.normalizedNote,
      isActive: input.isActive,
      createdAtMs: 1,
      updatedAtMs: 1,
    );
    customers.add(
      CustomerListItem(
        customer: customer,
        outstandingDebt: 0,
        totalPaid: 0,
        salesCount: 0,
      ),
    );
    return customer;
  }

  @override
  Future<Customer> deactivateCustomer(int customerId) async {
    return _setActive(customerId, false);
  }

  @override
  Future<bool> deleteCustomerIfSafe(int customerId) async {
    if (!await canHardDeleteCustomer(customerId)) {
      return false;
    }
    customers.removeWhere((item) => item.customer.id == customerId);
    return true;
  }

  @override
  Future<Customer> getCustomerById(int customerId) async {
    return customers
        .firstWhere((item) => item.customer.id == customerId)
        .customer;
  }

  @override
  Future<CustomerDetail> getCustomerDetail(int customerId) async {
    final customer = await getCustomerById(customerId);
    final summary = await getCustomerSummary(customerId);
    return CustomerDetail(
      customer: customer,
      summary: summary,
      sales: const [],
      payments: const [],
    );
  }

  @override
  Future<List<CustomerPaymentHistoryItem>> getCustomerPayments(
    int customerId,
  ) async {
    return const [];
  }

  @override
  Future<List<CustomerSaleHistoryItem>> getCustomerSales(int customerId) async {
    return const [];
  }

  @override
  Future<CustomerListItem> getCustomerSummary(int customerId) async {
    return customers.firstWhere((item) => item.customer.id == customerId);
  }

  @override
  Future<List<CustomerListItem>> getCustomers({
    CustomerFilters filters = const CustomerFilters(),
  }) async {
    return customers;
  }

  @override
  Future<List<CustomerListItem>> searchCustomers(String query) async {
    return customers
        .where(
          (item) =>
              item.customer.name.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
  }

  @override
  Future<Customer> updateCustomer({
    required int customerId,
    required CustomerInput input,
  }) async {
    final index = customers.indexWhere(
      (item) => item.customer.id == customerId,
    );
    final updated = Customer(
      id: customerId,
      name: input.trimmedName,
      phone: input.normalizedPhone,
      note: input.normalizedNote,
      isActive: input.isActive,
      createdAtMs: customers[index].customer.createdAtMs,
      updatedAtMs: 2,
    );
    customers[index] = CustomerListItem(
      customer: updated,
      outstandingDebt: customers[index].outstandingDebt,
      totalPaid: customers[index].totalPaid,
      salesCount: customers[index].salesCount,
      lastSaleAtMs: customers[index].lastSaleAtMs,
    );
    return updated;
  }

  Customer _setActive(int customerId, bool isActive) {
    final index = customers.indexWhere(
      (item) => item.customer.id == customerId,
    );
    final current = customers[index];
    final updated = Customer(
      id: current.customer.id,
      name: current.customer.name,
      phone: current.customer.phone,
      note: current.customer.note,
      isActive: isActive,
      createdAtMs: current.customer.createdAtMs,
      updatedAtMs: 2,
    );
    customers[index] = CustomerListItem(
      customer: updated,
      outstandingDebt: current.outstandingDebt,
      totalPaid: current.totalPaid,
      salesCount: current.salesCount,
      lastSaleAtMs: current.lastSaleAtMs,
    );
    return updated;
  }
}
