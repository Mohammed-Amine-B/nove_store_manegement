import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/core/database/sqlite_database_service.dart';
import 'package:nove_store_manegement/core/storage/app_paths.dart';
import 'package:nove_store_manegement/features/customers/data/sqlite_customer_repository.dart';
import 'package:nove_store_manegement/features/customers/domain/customer.dart';
import 'package:nove_store_manegement/features/customers/domain/customer_filters.dart';
import 'package:nove_store_manegement/features/customers/domain/customer_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDirectory;
  late SqliteDatabaseService databaseService;
  late SqliteCustomerRepository repository;

  setUp(() async {
    sqfliteFfiInit();
    tempDirectory = await Directory.systemTemp.createTemp(
      'nove_customers_test_',
    );
    databaseService = SqliteDatabaseService(
      appPathService: AppPathService(
        documentsDirectory: () async => tempDirectory,
      ),
      databaseFactory: databaseFactoryFfi,
    );
    repository = SqliteCustomerRepository(databaseService: databaseService);
  });

  tearDown(() async {
    await databaseService.close();
    await tempDirectory.delete(recursive: true);
  });

  test('creates customer and normalizes optional fields', () async {
    final customer = await repository.createCustomer(
      const CustomerInput(
        name: '  Ahmed Benali  ',
        phone: ' 0555 12 34 56 ',
        note: ' Regular customer ',
      ),
    );

    expect(customer.id, greaterThan(0));
    expect(customer.name, 'Ahmed Benali');
    expect(customer.phone, '0555 12 34 56');
    expect(customer.note, 'Regular customer');
    expect(customer.isActive, isTrue);
  });

  test('rejects empty customer name', () async {
    expect(
      () => repository.createCustomer(const CustomerInput(name: '   ')),
      throwsA(
        isA<CustomerFailure>().having(
          (error) => error.message,
          'message',
          'Customer name is required.',
        ),
      ),
    );
  });

  test('empty phone and note become null', () async {
    final customer = await repository.createCustomer(
      const CustomerInput(name: 'Fatima Rahmani', phone: ' ', note: ''),
    );

    expect(customer.phone, isNull);
    expect(customer.note, isNull);
  });

  test('updates customer', () async {
    final customer = await repository.createCustomer(
      const CustomerInput(name: 'Samira Khelifi'),
    );

    final updated = await repository.updateCustomer(
      customerId: customer.id,
      input: const CustomerInput(
        name: 'Samira K.',
        phone: '0770 98 11 22',
        note: 'Inactive account',
        isActive: false,
      ),
    );

    expect(updated.name, 'Samira K.');
    expect(updated.phone, '0770 98 11 22');
    expect(updated.note, 'Inactive account');
    expect(updated.isActive, isFalse);
  });

  test('searches and filters customers', () async {
    final ahmed = await repository.createCustomer(
      const CustomerInput(name: 'Ahmed Benali', phone: '0555 12 34 56'),
    );
    await repository.createCustomer(
      const CustomerInput(name: 'Fatima Rahmani', phone: '0666 22 45 77'),
    );
    await repository.createCustomer(
      const CustomerInput(name: 'Inactive Customer', isActive: false),
    );
    await _insertActiveSale(
      databaseService,
      customerId: ahmed.id,
      total: 500,
      remaining: 500,
    );

    final searchResults = await repository.searchCustomers('0555');
    final debtResults = await repository.getCustomers(
      filters: const CustomerFilters(
        debtStatus: CustomerDebtStatusFilter.hasDebt,
      ),
    );
    final inactiveResults = await repository.getCustomers(
      filters: const CustomerFilters(
        activeStatus: CustomerActiveStatusFilter.inactive,
      ),
    );

    expect(searchResults.single.customer.name, 'Ahmed Benali');
    expect(debtResults.single.customer.name, 'Ahmed Benali');
    expect(inactiveResults.single.customer.name, 'Inactive Customer');
  });

  test('deactivates and activates customer', () async {
    final customer = await repository.createCustomer(
      const CustomerInput(name: 'Yacine Haddad'),
    );

    final deactivated = await repository.deactivateCustomer(customer.id);
    final activated = await repository.activateCustomer(customer.id);

    expect(deactivated.isActive, isFalse);
    expect(activated.isActive, isTrue);
  });

  test('deletes safe customer', () async {
    final customer = await repository.createCustomer(
      const CustomerInput(name: 'Mohamed Amine'),
    );

    final canDelete = await repository.canHardDeleteCustomer(customer.id);
    final deleted = await repository.deleteCustomerIfSafe(customer.id);
    final customers = await repository.getCustomers();

    expect(canDelete, isTrue);
    expect(deleted, isTrue);
    expect(customers, isEmpty);
  });

  test('blocks hard delete when customer has sales or payments', () async {
    final withSale = await repository.createCustomer(
      const CustomerInput(name: 'Sale Customer'),
    );
    final withPayment = await repository.createCustomer(
      const CustomerInput(name: 'Payment Customer'),
    );
    await _insertActiveSale(databaseService, customerId: withSale.id);
    await _insertPayment(databaseService, customerId: withPayment.id);

    expect(await repository.canHardDeleteCustomer(withSale.id), isFalse);
    expect(await repository.deleteCustomerIfSafe(withSale.id), isFalse);
    expect(await repository.canHardDeleteCustomer(withPayment.id), isFalse);
    expect(await repository.deleteCustomerIfSafe(withPayment.id), isFalse);
  });

  test(
    'customer summary excludes cancelled sales and voided payments',
    () async {
      final customer = await repository.createCustomer(
        const CustomerInput(name: 'Ahmed Benali'),
      );
      await _insertActiveSale(
        databaseService,
        customerId: customer.id,
        total: 1000,
        paid: 200,
        remaining: 800,
        soldAtMs: 100,
      );
      await _insertActiveSale(
        databaseService,
        customerId: customer.id,
        total: 500,
        paid: 0,
        remaining: 500,
        status: 'cancelled',
        soldAtMs: 200,
      );
      await _insertPayment(
        databaseService,
        customerId: customer.id,
        amount: 300,
      );
      await _insertPayment(
        databaseService,
        customerId: customer.id,
        amount: 100,
        status: 'voided',
      );

      final summary = await repository.getCustomerSummary(customer.id);

      expect(summary.outstandingDebt, 500);
      expect(summary.totalPaid, 500);
      expect(summary.salesCount, 1);
      expect(summary.lastSaleAtMs, 100);
    },
  );

  test(
    'customer detail loads sales and payments including inactive rows',
    () async {
      final customer = await repository.createCustomer(
        const CustomerInput(name: 'Ahmed Benali', note: 'Pays weekly'),
      );
      await _insertCustomerSaleWithItem(
        databaseService,
        customerId: customer.id,
        productName: 'Milk Pack',
        quantity: 3,
        unitPrice: 95,
        total: 285,
        paid: 100,
        remaining: 185,
        soldAtMs: 100,
      );
      await _insertCustomerSaleWithItem(
        databaseService,
        customerId: customer.id,
        productName: 'Bread',
        quantity: 5,
        unitPrice: 15,
        total: 75,
        remaining: 75,
        status: 'cancelled',
        soldAtMs: 90,
      );
      await _insertPayment(
        databaseService,
        customerId: customer.id,
        amount: 200,
      );
      await _insertPayment(
        databaseService,
        customerId: customer.id,
        amount: 50,
        status: 'voided',
        voidReason: 'Wrong customer',
      );

      final detail = await repository.getCustomerDetail(customer.id);

      expect(detail.customer.name, 'Ahmed Benali');
      expect(detail.summary.outstandingDebt, -15);
      expect(detail.summary.totalPaid, 300);
      expect(detail.summary.salesCount, 1);
      expect(detail.sales, hasLength(2));
      expect(detail.sales.first.productNameSnapshot, 'Milk Pack');
      expect(detail.sales.last.status, 'cancelled');
      expect(detail.payments, hasLength(2));
      expect(detail.payments.first.status, 'voided');
      expect(detail.payments.first.voidReason, 'Wrong customer');
    },
  );

  test('missing customer detail reports readable error', () async {
    expect(
      () => repository.getCustomerDetail(999),
      throwsA(
        isA<CustomerFailure>().having(
          (error) => error.message,
          'message',
          'Customer was not found.',
        ),
      ),
    );
  });
}

Future<void> _insertActiveSale(
  SqliteDatabaseService databaseService, {
  required int customerId,
  int total = 1000,
  int paid = 0,
  int remaining = 1000,
  String status = 'active',
  int soldAtMs = 1,
}) async {
  final db = await databaseService.open();
  await db.insert('sales', {
    'customer_id': customerId,
    'sold_at_ms': soldAtMs,
    'total_amount_minor': total,
    'paid_amount_minor': paid,
    'remaining_amount_minor': remaining,
    'payment_status': remaining == 0
        ? 'paid'
        : paid == 0
        ? 'unpaid'
        : 'partial',
    'status': status,
    'created_at_ms': soldAtMs,
    'updated_at_ms': soldAtMs,
  });
}

Future<void> _insertPayment(
  SqliteDatabaseService databaseService, {
  required int customerId,
  int amount = 250,
  String status = 'active',
  String? voidReason,
}) async {
  final db = await databaseService.open();
  await db.insert('customer_payments', {
    'customer_id': customerId,
    'amount_minor': amount,
    'paid_at_ms': 1,
    'note': 'Payment note',
    'status': status,
    'void_reason': voidReason,
    'created_at_ms': 1,
    'updated_at_ms': 1,
  });
}

Future<void> _insertCustomerSaleWithItem(
  SqliteDatabaseService databaseService, {
  required int customerId,
  required String productName,
  required int quantity,
  required int unitPrice,
  required int total,
  int paid = 0,
  int remaining = 0,
  String status = 'active',
  int soldAtMs = 1,
}) async {
  final db = await databaseService.open();
  final categoryId = await db.insert('categories', {
    'name': 'Category $productName',
    'created_at_ms': 1,
    'updated_at_ms': 1,
  });
  final productId = await db.insert('products', {
    'name': productName,
    'category_id': categoryId,
    'selling_price_minor': unitPrice,
    'quantity': 10,
    'is_active': 1,
    'created_at_ms': 1,
    'updated_at_ms': 1,
  });
  final saleId = await db.insert('sales', {
    'customer_id': customerId,
    'sold_at_ms': soldAtMs,
    'total_amount_minor': total,
    'paid_amount_minor': paid,
    'remaining_amount_minor': remaining,
    'payment_status': remaining == 0
        ? 'paid'
        : paid == 0
        ? 'unpaid'
        : 'partial',
    'status': status,
    'created_at_ms': soldAtMs,
    'updated_at_ms': soldAtMs,
  });
  await db.insert('sale_items', {
    'sale_id': saleId,
    'product_id': productId,
    'product_name_snapshot': productName,
    'category_name_snapshot': 'Category $productName',
    'quantity_sold': quantity,
    'unit_price_snapshot_minor': unitPrice,
    'purchase_price_snapshot_minor': null,
    'total_amount_minor': total,
  });
}
