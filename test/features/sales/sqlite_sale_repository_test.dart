import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/core/database/sqlite_database_service.dart';
import 'package:nove_store_manegement/core/storage/app_paths.dart';
import 'package:nove_store_manegement/features/sales/data/sqlite_sale_repository.dart';
import 'package:nove_store_manegement/features/sales/data/sqlite_sale_transaction_service.dart';
import 'package:nove_store_manegement/features/sales/domain/create_sale_request.dart';
import 'package:nove_store_manegement/features/sales/domain/sale.dart';
import 'package:nove_store_manegement/features/sales/domain/sale_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDirectory;
  late SqliteDatabaseService databaseService;
  late SqliteSaleRepository repository;
  late SqliteSaleTransactionService transactionService;
  late int categoryId;
  late int productId;
  late int soldAtMs;

  setUp(() async {
    sqfliteFfiInit();
    tempDirectory = await Directory.systemTemp.createTemp('nove_sales_test_');
    databaseService = SqliteDatabaseService(
      appPathService: AppPathService(
        documentsDirectory: () async => tempDirectory,
      ),
      databaseFactory: databaseFactoryFfi,
    );
    repository = SqliteSaleRepository(databaseService: databaseService);
    transactionService = SqliteSaleTransactionService(
      databaseService: databaseService,
      saleRepository: repository,
    );
    categoryId = await _insertCategory(databaseService, 'Dairy');
    productId = await _insertProduct(
      databaseService,
      categoryId: categoryId,
      name: 'Milk Pack',
      purchasePriceMinor: 7000,
      sellingPriceMinor: 9500,
      quantity: 8,
    );
    soldAtMs = DateTime(2026, 5, 4, 10).toUtc().millisecondsSinceEpoch;
  });

  tearDown(() async {
    await databaseService.close();
    await tempDirectory.delete(recursive: true);
  });

  test('creates normal sale and decreases stock', () async {
    final sale = await transactionService.createNormalSale(
      CreateSaleRequest(
        productId: productId,
        quantity: 3,
        unitPriceMinor: 9600,
        soldAtMs: soldAtMs,
      ),
    );

    final product = await _productRow(databaseService, productId);

    expect(sale.id, greaterThan(0));
    expect(sale.customerId, isNull);
    expect(sale.totalAmountMinor, 28800);
    expect(sale.paidAmountMinor, 28800);
    expect(sale.remainingAmountMinor, 0);
    expect(sale.paymentStatus, SalePaymentStatus.paid);
    expect(sale.status, SaleStatus.active);
    expect(product['quantity'], 5);
  });

  test('stores sale item snapshots', () async {
    final sale = await transactionService.createNormalSale(
      CreateSaleRequest(
        productId: productId,
        quantity: 2,
        unitPriceMinor: 9900,
        soldAtMs: soldAtMs,
      ),
    );

    expect(sale.item.productNameSnapshot, 'Milk Pack');
    expect(sale.item.categoryNameSnapshot, 'Dairy');
    expect(sale.item.quantitySold, 2);
    expect(sale.item.unitPriceSnapshotMinor, 9900);
    expect(sale.item.purchasePriceSnapshotMinor, 7000);
    expect(sale.item.totalAmountMinor, 19800);
  });

  test('cannot sell more than available stock', () async {
    expect(
      () => transactionService.createNormalSale(
        CreateSaleRequest(
          productId: productId,
          quantity: 9,
          unitPriceMinor: 9500,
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
    expect((await _productRow(databaseService, productId))['quantity'], 8);
  });

  test('cannot sell inactive product', () async {
    await _setProductActive(databaseService, productId, false);

    expect(
      () => transactionService.createNormalSale(
        CreateSaleRequest(
          productId: productId,
          quantity: 1,
          unitPriceMinor: 9500,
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
    'invalid quantity and unit price are rejected without stock change',
    () async {
      expect(
        () => transactionService.createNormalSale(
          CreateSaleRequest(
            productId: productId,
            quantity: 0,
            unitPriceMinor: 9500,
            soldAtMs: soldAtMs,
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
        () => transactionService.createNormalSale(
          CreateSaleRequest(
            productId: productId,
            quantity: 1,
            unitPriceMinor: -1,
            soldAtMs: soldAtMs,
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
      expect((await _productRow(databaseService, productId))['quantity'], 8);
    },
  );

  test('today sales query returns expected rows', () async {
    await transactionService.createNormalSale(
      CreateSaleRequest(
        productId: productId,
        quantity: 1,
        unitPriceMinor: 9500,
        soldAtMs: soldAtMs,
      ),
    );

    final sales = await repository.getTodaySales(now: DateTime(2026, 5, 4, 12));

    expect(sales, hasLength(1));
    expect(sales.single.item.productNameSnapshot, 'Milk Pack');
  });

  test('today summary excludes cancelled sales from active totals', () async {
    await transactionService.createNormalSale(
      CreateSaleRequest(
        productId: productId,
        quantity: 2,
        unitPriceMinor: 9500,
        soldAtMs: soldAtMs,
      ),
    );
    await _insertCancelledSale(
      databaseService,
      productId: productId,
      soldAtMs: soldAtMs,
    );

    final summary = await repository.getTodaySummary(
      now: DateTime(2026, 5, 4, 12),
    );

    expect(summary.totalRevenueMinor, 19000);
    expect(summary.salesCount, 1);
    expect(summary.totalItemsSold, 2);
    expect(summary.cancelledSalesCount, 1);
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

Future<Map<String, Object?>> _productRow(
  SqliteDatabaseService databaseService,
  int productId,
) async {
  final db = await databaseService.open();
  final rows = await db.query(
    'products',
    where: 'product_id = ?',
    whereArgs: [productId],
    limit: 1,
  );
  return rows.single;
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

Future<void> _insertCancelledSale(
  SqliteDatabaseService databaseService, {
  required int productId,
  required int soldAtMs,
}) async {
  final db = await databaseService.open();
  final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
  final saleId = await db.insert('sales', {
    'sold_at_ms': soldAtMs,
    'total_amount_minor': 9500,
    'paid_amount_minor': 9500,
    'remaining_amount_minor': 0,
    'payment_status': 'paid',
    'status': 'cancelled',
    'cancel_reason': 'Test cancellation',
    'cancelled_at_ms': nowMs,
    'created_at_ms': nowMs,
    'updated_at_ms': nowMs,
  });
  await db.insert('sale_items', {
    'sale_id': saleId,
    'product_id': productId,
    'product_name_snapshot': 'Milk Pack',
    'category_name_snapshot': 'Dairy',
    'quantity_sold': 1,
    'unit_price_snapshot_minor': 9500,
    'purchase_price_snapshot_minor': 7000,
    'total_amount_minor': 9500,
  });
}
