import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/core/database/sqlite_database_service.dart';
import 'package:nove_store_manegement/core/storage/app_paths.dart';
import 'package:nove_store_manegement/features/customers/data/sqlite_customer_repository.dart';
import 'package:nove_store_manegement/features/sales/data/sqlite_sale_repository.dart';
import 'package:nove_store_manegement/features/sales/data/sqlite_sale_transaction_service.dart';
import 'package:nove_store_manegement/features/sales/domain/create_customer_sale_request.dart';
import 'package:nove_store_manegement/features/sales/domain/sale.dart';
import 'package:nove_store_manegement/features/sales/domain/sale_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDirectory;
  late SqliteDatabaseService databaseService;
  late SqliteSaleRepository saleRepository;
  late SqliteCustomerRepository customerRepository;
  late SqliteSaleTransactionService transactionService;
  late int categoryId;
  late int productId;
  late int customerId;
  late int soldAtMs;

  setUp(() async {
    sqfliteFfiInit();
    tempDirectory = await Directory.systemTemp.createTemp(
      'nove_customer_sale_tx_test_',
    );
    databaseService = SqliteDatabaseService(
      appPathService: AppPathService(
        documentsDirectory: () async => tempDirectory,
      ),
      databaseFactory: databaseFactoryFfi,
    );
    saleRepository = SqliteSaleRepository(databaseService: databaseService);
    customerRepository = SqliteCustomerRepository(
      databaseService: databaseService,
    );
    transactionService = SqliteSaleTransactionService(
      databaseService: databaseService,
      saleRepository: saleRepository,
    );
    categoryId = await _insertCategory(databaseService, 'Dairy');
    productId = await _insertProduct(
      databaseService,
      categoryId: categoryId,
      name: 'Milk Pack',
      purchasePriceMinor: 80,
      sellingPriceMinor: 120,
      quantity: 10,
    );
    customerId = await _insertCustomer(databaseService, name: 'Ahmed Benali');
    soldAtMs = DateTime(2026, 5, 4, 10).toUtc().millisecondsSinceEpoch;
  });

  tearDown(() async {
    await databaseService.close();
    await tempDirectory.delete(recursive: true);
  });

  test('creates unpaid customer sale', () async {
    final sale = await transactionService.createCustomerSale(
      CreateCustomerSaleRequest(
        customerId: customerId,
        productId: productId,
        quantity: 2,
        unitPriceMinor: 120,
        paidAmountMinor: 0,
        soldAtMs: soldAtMs,
      ),
    );

    expect(sale.customerId, customerId);
    expect(sale.totalAmountMinor, 240);
    expect(sale.paidAmountMinor, 0);
    expect(sale.remainingAmountMinor, 240);
    expect(sale.paymentStatus, SalePaymentStatus.unpaid);
    expect(sale.status, SaleStatus.active);
  });

  test('creates partial customer sale', () async {
    final sale = await transactionService.createCustomerSale(
      CreateCustomerSaleRequest(
        customerId: customerId,
        productId: productId,
        quantity: 2,
        unitPriceMinor: 120,
        paidAmountMinor: 100,
        soldAtMs: soldAtMs,
      ),
    );

    expect(sale.totalAmountMinor, 240);
    expect(sale.paidAmountMinor, 100);
    expect(sale.remainingAmountMinor, 140);
    expect(sale.paymentStatus, SalePaymentStatus.partial);
  });

  test('creates paid customer sale', () async {
    final sale = await transactionService.createCustomerSale(
      CreateCustomerSaleRequest(
        customerId: customerId,
        productId: productId,
        quantity: 2,
        unitPriceMinor: 120,
        paidAmountMinor: 240,
        soldAtMs: soldAtMs,
      ),
    );

    expect(sale.totalAmountMinor, 240);
    expect(sale.paidAmountMinor, 240);
    expect(sale.remainingAmountMinor, 0);
    expect(sale.paymentStatus, SalePaymentStatus.paid);
  });

  test('stock decreases and sale item snapshots are stored', () async {
    final sale = await transactionService.createCustomerSale(
      CreateCustomerSaleRequest(
        customerId: customerId,
        productId: productId,
        quantity: 3,
        unitPriceMinor: 125,
        paidAmountMinor: 125,
        soldAtMs: soldAtMs,
      ),
    );

    expect(await _productQuantity(databaseService, productId), 7);
    expect(sale.item.productNameSnapshot, 'Milk Pack');
    expect(sale.item.categoryNameSnapshot, 'Dairy');
    expect(sale.item.quantitySold, 3);
    expect(sale.item.unitPriceSnapshotMinor, 125);
    expect(sale.item.purchasePriceSnapshotMinor, 80);
    expect(sale.item.totalAmountMinor, 375);
  });

  test('customer debt summary increases by remaining amount', () async {
    await transactionService.createCustomerSale(
      CreateCustomerSaleRequest(
        customerId: customerId,
        productId: productId,
        quantity: 2,
        unitPriceMinor: 120,
        paidAmountMinor: 100,
        soldAtMs: soldAtMs,
      ),
    );

    final summary = await customerRepository.getCustomerSummary(customerId);

    expect(summary.outstandingDebt, 140);
    expect(summary.totalPaid, 100);
    expect(summary.salesCount, 1);
    expect(summary.lastSaleAtMs, soldAtMs);
  });

  test('paid amount cannot exceed total and stock remains unchanged', () async {
    expect(
      () => transactionService.createCustomerSale(
        CreateCustomerSaleRequest(
          customerId: customerId,
          productId: productId,
          quantity: 2,
          unitPriceMinor: 120,
          paidAmountMinor: 241,
          soldAtMs: soldAtMs,
        ),
      ),
      throwsA(
        isA<SaleFailure>().having(
          (error) => error.message,
          'message',
          'Paid amount cannot exceed total.',
        ),
      ),
    );

    expect(await _productQuantity(databaseService, productId), 10);
  });

  test('inactive customer is rejected', () async {
    await _setCustomerActive(databaseService, customerId, false);

    expect(
      () => transactionService.createCustomerSale(
        CreateCustomerSaleRequest(
          customerId: customerId,
          productId: productId,
          quantity: 1,
          unitPriceMinor: 120,
          paidAmountMinor: 0,
          soldAtMs: soldAtMs,
        ),
      ),
      throwsA(
        isA<SaleFailure>().having(
          (error) => error.message,
          'message',
          'Customer is inactive.',
        ),
      ),
    );
  });

  test('inactive product is rejected', () async {
    await _setProductActive(databaseService, productId, false);

    expect(
      () => transactionService.createCustomerSale(
        CreateCustomerSaleRequest(
          customerId: customerId,
          productId: productId,
          quantity: 1,
          unitPriceMinor: 120,
          paidAmountMinor: 0,
          soldAtMs: soldAtMs,
        ),
      ),
      throwsA(
        isA<SaleFailure>().having(
          (error) => error.message,
          'message',
          'Product is inactive.',
        ),
      ),
    );
  });

  test(
    'insufficient stock is rejected and rollback leaves stock unchanged',
    () async {
      expect(
        () => transactionService.createCustomerSale(
          CreateCustomerSaleRequest(
            customerId: customerId,
            productId: productId,
            quantity: 11,
            unitPriceMinor: 120,
            paidAmountMinor: 0,
            soldAtMs: soldAtMs,
          ),
        ),
        throwsA(
          isA<SaleFailure>().having(
            (error) => error.message,
            'message',
            'Not enough stock available.',
          ),
        ),
      );
      expect(await _productQuantity(databaseService, productId), 10);
    },
  );

  test('invalid customer sale values are rejected', () async {
    expect(
      () => transactionService.createCustomerSale(
        CreateCustomerSaleRequest(
          customerId: customerId,
          productId: productId,
          quantity: 0,
          unitPriceMinor: 120,
          paidAmountMinor: 0,
        ),
      ),
      throwsA(
        isA<SaleFailure>().having(
          (error) => error.message,
          'message',
          'Quantity must be greater than 0.',
        ),
      ),
    );
    expect(
      () => transactionService.createCustomerSale(
        CreateCustomerSaleRequest(
          customerId: customerId,
          productId: productId,
          quantity: 1,
          unitPriceMinor: -1,
          paidAmountMinor: 0,
        ),
      ),
      throwsA(
        isA<SaleFailure>().having(
          (error) => error.message,
          'message',
          'Sale price cannot be negative.',
        ),
      ),
    );
    expect(
      () => transactionService.createCustomerSale(
        CreateCustomerSaleRequest(
          customerId: customerId,
          productId: productId,
          quantity: 1,
          unitPriceMinor: 120,
          paidAmountMinor: -1,
        ),
      ),
      throwsA(
        isA<SaleFailure>().having(
          (error) => error.message,
          'message',
          'Paid amount cannot be negative.',
        ),
      ),
    );
  });
}

Future<int> _insertCategory(
  SqliteDatabaseService databaseService,
  String name,
) async {
  final db = await databaseService.open();
  final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
  return db.insert('categories', {
    'name': name,
    'created_at_ms': nowMs,
    'updated_at_ms': nowMs,
  });
}

Future<int> _insertProduct(
  SqliteDatabaseService databaseService, {
  required int categoryId,
  required String name,
  required int sellingPriceMinor,
  required int quantity,
  int? purchasePriceMinor,
}) async {
  final db = await databaseService.open();
  final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
  return db.insert('products', {
    'name': name,
    'category_id': categoryId,
    'purchase_price_minor': purchasePriceMinor,
    'selling_price_minor': sellingPriceMinor,
    'quantity': quantity,
    'is_active': 1,
    'created_at_ms': nowMs,
    'updated_at_ms': nowMs,
  });
}

Future<int> _insertCustomer(
  SqliteDatabaseService databaseService, {
  required String name,
}) async {
  final db = await databaseService.open();
  final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
  return db.insert('customers', {
    'name': name,
    'is_active': 1,
    'created_at_ms': nowMs,
    'updated_at_ms': nowMs,
  });
}

Future<int> _productQuantity(
  SqliteDatabaseService databaseService,
  int productId,
) async {
  final db = await databaseService.open();
  final rows = await db.query(
    'products',
    columns: ['quantity'],
    where: 'product_id = ?',
    whereArgs: [productId],
    limit: 1,
  );
  return rows.single['quantity'] as int;
}

Future<void> _setCustomerActive(
  SqliteDatabaseService databaseService,
  int customerId,
  bool isActive,
) async {
  final db = await databaseService.open();
  await db.update(
    'customers',
    {'is_active': isActive ? 1 : 0},
    where: 'customer_id = ?',
    whereArgs: [customerId],
  );
}

Future<void> _setProductActive(
  SqliteDatabaseService databaseService,
  int productId,
  bool isActive,
) async {
  final db = await databaseService.open();
  await db.update(
    'products',
    {'is_active': isActive ? 1 : 0},
    where: 'product_id = ?',
    whereArgs: [productId],
  );
}
