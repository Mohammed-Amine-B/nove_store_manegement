import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/features/customers/domain/customer.dart';
import 'package:nove_store_manegement/features/customers/domain/customer_detail.dart';
import 'package:nove_store_manegement/features/customers/domain/customer_filters.dart';
import 'package:nove_store_manegement/features/customers/domain/customer_list_item.dart';
import 'package:nove_store_manegement/features/customers/domain/customer_repository.dart';
import 'package:nove_store_manegement/features/customers/presentation/cubit/customer_cubit.dart';
import 'package:nove_store_manegement/features/customers/presentation/customers_page.dart';
import 'package:nove_store_manegement/features/products/domain/product.dart';
import 'package:nove_store_manegement/features/products/domain/product_filters.dart';
import 'package:nove_store_manegement/features/products/domain/product_repository.dart';
import 'package:nove_store_manegement/features/sales/domain/archive_sale_requests.dart';
import 'package:nove_store_manegement/features/sales/domain/create_customer_sale_request.dart';
import 'package:nove_store_manegement/features/sales/domain/create_sale_request.dart';
import 'package:nove_store_manegement/features/sales/domain/sale.dart';
import 'package:nove_store_manegement/features/sales/domain/sale_item.dart';
import 'package:nove_store_manegement/features/sales/domain/sale_repository.dart';
import 'package:nove_store_manegement/features/sales/domain/sale_transaction_service.dart';
import 'package:nove_store_manegement/features/customers/domain/customer_payment_request.dart';

void main() {
  testWidgets('customers page loads real customer rows from cubit', (
    tester,
  ) async {
    await _pumpCustomersPage(tester);

    expect(find.text('Customers'), findsOneWidget);
    expect(find.text('TOTAL CUSTOMERS'), findsOneWidget);
    expect(find.text('2'), findsAtLeastNWidgets(1));
    expect(find.text('Ahmed Benali'), findsOneWidget);
    expect(find.text('Fatima Rahmani'), findsOneWidget);
    expect(find.text('3,500 DA'), findsAtLeastNWidgets(1));
    expect(
      find.byTooltip('Quick Payment / فارسمو (0 Debt)'),
      findsAtLeastNWidgets(1),
    );
  });

  testWidgets('creates customer and shows it in the list', (tester) async {
    final repository = _FakeCustomerRepository(_seedCustomers());
    await _pumpCustomersPage(tester, repository: repository);

    await tester.tap(find.text('Add Customer'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(
      find.widgetWithText(TextField, 'Full Name *'),
      'Yacine Haddad',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Phone optional'),
      '0550 11 22 33',
    );
    await tester.tap(find.text('Save'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Yacine Haddad'), findsOneWidget);
    expect(find.text('0550 11 22 33'), findsOneWidget);
  });

  testWidgets('edits customer and updates visible row', (tester) async {
    final repository = _FakeCustomerRepository(_seedCustomers());
    await _pumpCustomersPage(tester, repository: repository);

    await tester.tap(find.byTooltip('Edit').first);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(
      find.widgetWithText(TextField, 'Full Name *'),
      'Ahmed B.',
    );
    await tester.tap(find.text('Save'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Ahmed B.'), findsOneWidget);
    expect(find.text('Ahmed Benali'), findsNothing);
  });

  testWidgets('filters customers by name and debt status', (tester) async {
    await _pumpCustomersPage(tester);

    await tester.enterText(
      find.widgetWithText(TextField, 'Customer name'),
      'Fatima',
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Fatima Rahmani'), findsOneWidget);
    expect(find.text('Ahmed Benali'), findsNothing);

    await tester.tap(find.text('Reset Filters'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('All debt'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Has debt').last);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Ahmed Benali'), findsOneWidget);
    expect(find.text('Fatima Rahmani'), findsNothing);
  });

  testWidgets('activate and deactivate flow updates row status', (
    tester,
  ) async {
    final repository = _FakeCustomerRepository(_seedCustomers());
    await _pumpCustomersPage(tester, repository: repository);

    await tester.tap(find.byTooltip('Deactivate').first);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Deactivate Customer'), findsOneWidget);
    await tester.tap(find.text('Confirm Deactivate'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.customers.first.customer.isActive, isFalse);
    expect(find.byTooltip('Activate'), findsAtLeastNWidgets(1));
  });

  testWidgets('payment actions remain clear for later phases', (tester) async {
    await _pumpCustomersPage(tester);

    await tester.tap(find.text('Quick Payment').first);
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.text('Customer payments will be implemented in a later phase.'),
      findsOneWidget,
    );
  });

  testWidgets('Customer detail page renders selected customer real detail', (
    tester,
  ) async {
    await _pumpCustomersPage(tester);

    await tester.tap(find.byTooltip('Open Details').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();

    expect(find.text('Customer Details'), findsOneWidget);
    expect(find.text('Customer Sales History'), findsOneWidget);
    expect(find.text('Payment History'), findsOneWidget);
    expect(find.text('S-0001'), findsOneWidget);
    expect(find.text('PAY-0003'), findsOneWidget);
  });

  testWidgets('customer sale dialog validates missing product', (tester) async {
    await _pumpCustomersPage(tester);

    await tester.tap(find.byTooltip('New Customer Sale').first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Confirm Sale'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Product is required.'), findsOneWidget);
  });

  testWidgets('unpaid customer sale updates debt and product stock', (
    tester,
  ) async {
    final customerRepository = _FakeCustomerRepository(_seedCustomers());
    final productRepository = _FakeProductRepository(_seedProducts());
    await _pumpCustomersPage(
      tester,
      repository: customerRepository,
      productRepository: productRepository,
    );

    await _openSaleDialogAndSelectProduct(tester, 'Milk Pack');
    await tester.enterText(find.widgetWithText(TextField, 'Quantity'), '2');
    await tester.enterText(find.widgetWithText(TextField, 'Paid amount'), '0');
    await tester.tap(find.text('Confirm Sale'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(productRepository.productById(1)!.quantity, 8);
    expect(customerRepository.customers.first.outstandingDebt, 3740);
    expect(find.text('3,740 DA'), findsAtLeastNWidgets(1));
  });

  testWidgets('customer sale dialog displays partial and paid statuses', (
    tester,
  ) async {
    final customerRepository = _FakeCustomerRepository(_seedCustomers());
    final productRepository = _FakeProductRepository(_seedProducts());
    await _pumpCustomersPage(
      tester,
      repository: customerRepository,
      productRepository: productRepository,
    );

    await _openSaleDialogAndSelectProduct(tester, 'Milk Pack');
    await tester.enterText(find.widgetWithText(TextField, 'Quantity'), '2');
    await tester.enterText(
      find.widgetWithText(TextField, 'Paid amount'),
      '100',
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('partial'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pump(const Duration(milliseconds: 200));

    await _openSaleDialogAndSelectProduct(tester, 'Bread');
    await tester.enterText(find.widgetWithText(TextField, 'Quantity'), '2');
    await tester.enterText(find.widgetWithText(TextField, 'Paid amount'), '30');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('paid'), findsOneWidget);
  });

  testWidgets('paid amount greater than total is rejected', (tester) async {
    final productRepository = _FakeProductRepository(_seedProducts());
    await _pumpCustomersPage(tester, productRepository: productRepository);

    await _openSaleDialogAndSelectProduct(tester, 'Bread');
    await tester.enterText(find.widgetWithText(TextField, 'Quantity'), '2');
    await tester.enterText(find.widgetWithText(TextField, 'Paid amount'), '31');
    await tester.tap(find.text('Confirm Sale'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Paid amount cannot exceed total.'), findsOneWidget);
  });

  testWidgets('insufficient stock is rejected', (tester) async {
    final productRepository = _FakeProductRepository(_seedProducts());
    await _pumpCustomersPage(tester, productRepository: productRepository);

    await _openSaleDialogAndSelectProduct(tester, 'Bread');
    await tester.enterText(find.widgetWithText(TextField, 'Quantity'), '99');
    await tester.tap(find.text('Confirm Sale'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Not enough stock available.'), findsOneWidget);
    expect(productRepository.productById(2)!.quantity, 6);
  });

  testWidgets('Customer Detail refreshes sales history after customer sale', (
    tester,
  ) async {
    final customerRepository = _FakeCustomerRepository(_seedCustomers());
    final productRepository = _FakeProductRepository(_seedProducts());
    await _pumpCustomersPage(
      tester,
      repository: customerRepository,
      productRepository: productRepository,
    );

    await tester.tap(find.byTooltip('Open Details').first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('New Customer Sale').first);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Bread'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.widgetWithText(TextField, 'Quantity'), '2');
    await tester.enterText(find.widgetWithText(TextField, 'Paid amount'), '10');
    await tester.tap(find.text('Confirm Sale'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Bread'), findsAtLeastNWidgets(1));
    expect(find.text('S-0002'), findsOneWidget);
    expect(find.text('partial'), findsAtLeastNWidgets(1));
    expect(find.text('20 DA'), findsAtLeastNWidgets(1));
    expect(productRepository.productById(2)!.quantity, 4);
  });
}

Future<void> _pumpCustomersPage(
  WidgetTester tester, {
  _FakeCustomerRepository? repository,
  _FakeProductRepository? productRepository,
  _FakeSaleTransactionService? transactionService,
}) async {
  tester.view.physicalSize = const Size(1800, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final customerRepository =
      repository ?? _FakeCustomerRepository(_seedCustomers());
  final products = productRepository ?? _FakeProductRepository(_seedProducts());
  final saleTransactionService =
      transactionService ??
      _FakeSaleTransactionService(
        customerRepository: customerRepository,
        productRepository: products,
      );
  final cubit = CustomerCubit(repository: customerRepository)..loadCustomers();
  addTearDown(cubit.close);

  await tester.pumpWidget(
    MaterialApp(
      home: RepositoryProvider<CustomerRepository>.value(
        value: customerRepository,
        child: BlocProvider.value(
          value: cubit,
          child: Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(24),
              child: CustomersPage(
                productRepository: products,
                saleTransactionService: saleTransactionService,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _openSaleDialogAndSelectProduct(
  WidgetTester tester,
  String productName,
) async {
  await tester.tap(find.byTooltip('New Customer Sale').first);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text(productName));
  await tester.pump(const Duration(milliseconds: 100));
}

List<CustomerListItem> _seedCustomers() {
  return [
    _item(
      id: 1,
      name: 'Ahmed Benali',
      phone: '0555 12 34 56',
      debt: 3500,
      paid: 12000,
      salesCount: 8,
    ),
    _item(
      id: 2,
      name: 'Fatima Rahmani',
      phone: '0666 22 45 77',
      debt: 0,
      paid: 9500,
      salesCount: 4,
    ),
  ];
}

List<Product> _seedProducts() {
  return [
    _product(
      id: 1,
      name: 'Milk Pack',
      categoryName: 'Dairy',
      barcode: '6130098765432',
      sellingPriceMinor: 120,
      quantity: 10,
    ),
    _product(
      id: 2,
      name: 'Bread',
      categoryName: 'Bakery',
      sellingPriceMinor: 15,
      quantity: 6,
    ),
  ];
}

Product _product({
  required int id,
  required String name,
  required String categoryName,
  required int sellingPriceMinor,
  required int quantity,
  String? barcode,
  bool isActive = true,
}) {
  return Product(
    id: id,
    name: name,
    categoryId: 1,
    categoryName: categoryName,
    barcode: barcode,
    purchasePriceMinor: 10,
    sellingPriceMinor: sellingPriceMinor,
    quantity: quantity,
    isActive: isActive,
    createdAtMs: 1,
    updatedAtMs: 1,
    stockStatus: ProductStockStatus.inStock,
  );
}

CustomerListItem _item({
  required int id,
  required String name,
  String? phone,
  int debt = 0,
  int paid = 0,
  int salesCount = 0,
  bool isActive = true,
}) {
  return CustomerListItem(
    customer: Customer(
      id: id,
      name: name,
      phone: phone,
      note: 'Mock note',
      isActive: isActive,
      createdAtMs: 1,
      updatedAtMs: 1,
    ),
    outstandingDebt: debt,
    totalPaid: paid,
    salesCount: salesCount,
    lastSaleAtMs: DateTime(2026, 5, 4).toUtc().millisecondsSinceEpoch,
  );
}

class _FakeCustomerRepository implements CustomerRepository {
  _FakeCustomerRepository(List<CustomerListItem> customers)
    : customers = List.of(customers) {
    salesByCustomer[1] = [
      const CustomerSaleHistoryItem(
        saleId: 1,
        productNameSnapshot: 'Milk Pack',
        quantity: 3,
        unitPrice: 95,
        total: 285,
        paidAmount: 100,
        remainingAmount: 185,
        paymentStatus: 'partial',
        soldAtMs: 1777885320000,
        status: 'active',
      ),
    ];
    paymentsByCustomer[1] = [
      const CustomerPaymentHistoryItem(
        paymentId: 3,
        amount: 500,
        paidAtMs: 1777809600000,
        note: 'Entered by mistake',
        status: 'voided',
        voidReason: 'Wrong customer',
      ),
    ];
  }

  final List<CustomerListItem> customers;
  final Map<int, List<CustomerSaleHistoryItem>> salesByCustomer = {};
  final Map<int, List<CustomerPaymentHistoryItem>> paymentsByCustomer = {};
  int nextSaleId = 2;

  @override
  Future<Customer> activateCustomer(int customerId) async {
    return _setActive(customerId, true);
  }

  @override
  Future<bool> canHardDeleteCustomer(int customerId) async => true;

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
      sales: List.of(salesByCustomer[customerId] ?? const []),
      payments: List.of(paymentsByCustomer[customerId] ?? const []),
    );
  }

  @override
  Future<List<CustomerPaymentHistoryItem>> getCustomerPayments(
    int customerId,
  ) async {
    return (await getCustomerDetail(customerId)).payments;
  }

  @override
Future<void> recordCustomerPayment(CustomerPaymentRequest request) async {}

  @override
  Future<List<CustomerSaleHistoryItem>> getCustomerSales(int customerId) async {
    return (await getCustomerDetail(customerId)).sales;
  }

  @override
  Future<CustomerListItem> getCustomerSummary(int customerId) async {
    return customers.firstWhere((item) => item.customer.id == customerId);
  }

  @override
  Future<List<CustomerListItem>> getCustomers({
    CustomerFilters filters = const CustomerFilters(),
  }) async {
    return customers.where((item) {
      final customer = item.customer;
      final nameQuery = filters.nameQuery?.trim().toLowerCase();
      final phoneQuery = filters.phoneQuery?.trim().toLowerCase();
      final matchesName =
          nameQuery == null ||
          nameQuery.isEmpty ||
          customer.name.toLowerCase().contains(nameQuery);
      final matchesPhone =
          phoneQuery == null ||
          phoneQuery.isEmpty ||
          (customer.phone ?? '').toLowerCase().contains(phoneQuery);
      final matchesDebt = switch (filters.debtStatus) {
        CustomerDebtStatusFilter.all => true,
        CustomerDebtStatusFilter.hasDebt => item.outstandingDebt > 0,
        CustomerDebtStatusFilter.noDebt => item.outstandingDebt <= 0,
      };
      final matchesActive = switch (filters.activeStatus) {
        CustomerActiveStatusFilter.all => true,
        CustomerActiveStatusFilter.active => customer.isActive,
        CustomerActiveStatusFilter.inactive => !customer.isActive,
      };
      return matchesName && matchesPhone && matchesDebt && matchesActive;
    }).toList();
  }

  @override
  Future<List<CustomerListItem>> searchCustomers(String query) {
    return getCustomers(
      filters: CustomerFilters(nameQuery: query, phoneQuery: query),
    );
  }

  @override
  Future<Customer> updateCustomer({
    required int customerId,
    required CustomerInput input,
  }) async {
    final index = customers.indexWhere(
      (item) => item.customer.id == customerId,
    );
    final current = customers[index];
    final updated = Customer(
      id: customerId,
      name: input.trimmedName,
      phone: input.normalizedPhone,
      note: input.normalizedNote,
      isActive: input.isActive,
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

  int recordCustomerSale({
    required CreateCustomerSaleRequest request,
    required Product product,
  }) {
    final saleId = nextSaleId++;
    final total = request.quantity * request.unitPriceMinor;
    final remaining = total - request.paidAmountMinor;
    final paymentStatus = remaining == 0
        ? 'paid'
        : request.paidAmountMinor > 0
        ? 'partial'
        : 'unpaid';

    final index = customers.indexWhere(
      (item) => item.customer.id == request.customerId,
    );
    final current = customers[index];
    customers[index] = CustomerListItem(
      customer: current.customer,
      outstandingDebt: current.outstandingDebt + remaining,
      totalPaid: current.totalPaid + request.paidAmountMinor,
      salesCount: current.salesCount + 1,
      lastSaleAtMs: request.soldAtMs,
    );
    salesByCustomer
        .putIfAbsent(request.customerId, () => [])
        .insert(
          0,
          CustomerSaleHistoryItem(
            saleId: saleId,
            productNameSnapshot: product.name,
            quantity: request.quantity,
            unitPrice: request.unitPriceMinor,
            total: total,
            paidAmount: request.paidAmountMinor,
            remainingAmount: remaining,
            paymentStatus: paymentStatus,
            soldAtMs: request.soldAtMs ?? 1,
            status: 'active',
          ),
        );
    return saleId;
  }
}

class _FakeProductRepository implements ProductRepository {
  _FakeProductRepository(List<Product> products) : products = List.of(products);

  final List<Product> products;

  @override
  Future<List<Product>> getProducts({
    ProductFilters filters = const ProductFilters(),
  }) async {
    return products.where((product) {
      final matchesActive = switch (filters.activeStatus) {
        ProductActiveStatusFilter.all => true,
        ProductActiveStatusFilter.active => product.isActive,
        ProductActiveStatusFilter.inactive => !product.isActive,
      };
      return matchesActive;
    }).toList();
  }

  @override
  Future<List<Product>> searchProducts(String query) async {
    final normalized = query.trim().toLowerCase();
    return products
        .where(
          (product) =>
              normalized.isEmpty ||
              product.name.toLowerCase().contains(normalized) ||
              (product.barcode?.toLowerCase().contains(normalized) ?? false),
        )
        .toList();
  }

  @override
  Future<Product> getProductById(int productId) async {
    final product = productById(productId);
    if (product == null) {
      throw const ProductFailure('Product was not found.');
    }
    return product;
  }

  @override
  Future<Product> getProductDetailsData(int productId) =>
      getProductById(productId);

  Product? productById(int productId) {
    for (final product in products) {
      if (product.id == productId) {
        return product;
      }
    }
    return null;
  }

  void decreaseStock(int productId, int quantity) {
    final index = products.indexWhere((product) => product.id == productId);
    final product = products[index];
    products[index] = _product(
      id: product.id,
      name: product.name,
      categoryName: product.categoryName,
      barcode: product.barcode,
      sellingPriceMinor: product.sellingPriceMinor,
      quantity: product.quantity - quantity,
      isActive: product.isActive,
    );
  }

  @override
  Future<Product> createProduct(ProductInput input) {
    throw UnimplementedError();
  }

  @override
  Future<Product> updateProduct({
    required int productId,
    required ProductInput input,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<bool> canHardDeleteProduct(int productId) async => false;

  @override
  Future<bool> deleteProductIfSafe(int productId) async => false;

  @override
  Future<Product> deactivateProduct(int productId) {
    throw UnimplementedError();
  }
}

class _FakeSaleTransactionService implements SaleTransactionService {
  const _FakeSaleTransactionService({
    required _FakeCustomerRepository customerRepository,
    required _FakeProductRepository productRepository,
  }) : _customerRepository = customerRepository,
       _productRepository = productRepository;

  final _FakeCustomerRepository _customerRepository;
  final _FakeProductRepository _productRepository;

  @override
  Future<Sale> createCustomerSale(CreateCustomerSaleRequest request) async {
    final customer = await _customerRepository.getCustomerById(
      request.customerId,
    );
    if (!customer.isActive) {
      throw const SaleFailure('Customer is inactive.');
    }
    final product = await _productRepository.getProductById(request.productId);
    if (!product.isActive) {
      throw const SaleFailure('Product is inactive.');
    }
    if (request.quantity > product.quantity) {
      throw const SaleFailure('Not enough stock available.');
    }
    final total = request.quantity * request.unitPriceMinor;
    if (request.paidAmountMinor > total) {
      throw const SaleFailure('Paid amount cannot exceed total.');
    }

    _productRepository.decreaseStock(request.productId, request.quantity);
    final saleId = _customerRepository.recordCustomerSale(
      request: request,
      product: product,
    );
    final remaining = total - request.paidAmountMinor;
    return Sale(
      id: saleId,
      customerId: request.customerId,
      soldAtMs: request.soldAtMs ?? 1,
      totalAmountMinor: total,
      paidAmountMinor: request.paidAmountMinor,
      remainingAmountMinor: remaining,
      paymentStatus: remaining == 0
          ? SalePaymentStatus.paid
          : request.paidAmountMinor > 0
          ? SalePaymentStatus.partial
          : SalePaymentStatus.unpaid,
      status: SaleStatus.active,
      createdAtMs: 1,
      updatedAtMs: 1,
      item: SaleItem(
        id: saleId,
        saleId: saleId,
        productId: product.id,
        productNameSnapshot: product.name,
        categoryNameSnapshot: product.categoryName,
        quantitySold: request.quantity,
        unitPriceSnapshotMinor: request.unitPriceMinor,
        purchasePriceSnapshotMinor: product.purchasePriceMinor,
        totalAmountMinor: total,
      ),
    );
  }

  @override
  Future<Sale> createNormalSale(CreateSaleRequest request) {
    throw UnimplementedError();
  }

  @override
  Future<Sale> addSaleToArchiveDate(AddArchiveSaleRequest request) {
    throw UnimplementedError();
  }

  @override
  Future<Sale> editArchivedSale(EditArchivedSaleRequest request) {
    throw UnimplementedError();
  }

  @override
  Future<Sale> cancelArchivedSale(CancelArchivedSaleRequest request) {
    throw UnimplementedError();
  }
}
