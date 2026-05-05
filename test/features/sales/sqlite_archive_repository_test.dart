import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/core/database/sqlite_database_service.dart';
import 'package:nove_store_manegement/core/storage/app_paths.dart';
import 'package:nove_store_manegement/features/sales/data/sqlite_sale_repository.dart';
import 'package:nove_store_manegement/features/sales/domain/archive_filters.dart';
import 'package:nove_store_manegement/features/sales/domain/sale.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDirectory;
  late SqliteDatabaseService databaseService;
  late SqliteSaleRepository repository;
  late int drinksCategoryId;
  late int dairyCategoryId;
  late int colaProductId;
  late int milkProductId;
  late int customerId;

  setUp(() async {
    sqfliteFfiInit();
    tempDirectory = await Directory.systemTemp.createTemp('nove_archive_test_');
    databaseService = SqliteDatabaseService(
      appPathService: AppPathService(
        documentsDirectory: () async => tempDirectory,
      ),
      databaseFactory: databaseFactoryFfi,
    );
    repository = SqliteSaleRepository(databaseService: databaseService);
    drinksCategoryId = await _insertCategory(databaseService, 'Drinks');
    dairyCategoryId = await _insertCategory(databaseService, 'Dairy');
    colaProductId = await _insertProduct(
      databaseService,
      categoryId: drinksCategoryId,
      name: 'Coca Cola 1L',
      barcode: '6130012345678',
      sellingPriceMinor: 120,
      quantity: 20,
    );
    milkProductId = await _insertProduct(
      databaseService,
      categoryId: dairyCategoryId,
      name: 'Milk Pack',
      barcode: '6130098765432',
      sellingPriceMinor: 95,
      quantity: 10,
    );
    customerId = await _insertCustomer(databaseService, 'Ahmed Benali');
  });

  tearDown(() async {
    await databaseService.close();
    await tempDirectory.delete(recursive: true);
  });

  test('date query returns only sales from the selected local day', () async {
    final selectedDate = DateTime(2026, 5, 4);
    await _insertSale(
      databaseService,
      productId: colaProductId,
      productName: 'Coca Cola 1L',
      categoryName: 'Drinks',
      quantity: 2,
      unitPriceMinor: 120,
      soldAt: DateTime(2026, 5, 4, 9, 14),
    );
    await _insertSale(
      databaseService,
      productId: milkProductId,
      productName: 'Milk Pack',
      categoryName: 'Dairy',
      quantity: 1,
      unitPriceMinor: 95,
      soldAt: DateTime(2026, 5, 5, 9, 14),
    );

    final rows = await repository.getSalesForDate(selectedDate: selectedDate);

    expect(rows, hasLength(1));
    expect(rows.single.productNameSnapshot, 'Coca Cola 1L');
    expect(rows.single.customerDisplayName, 'Walk-in');
  });

  test('archive summary excludes cancelled sales from active totals', () async {
    final selectedDate = DateTime(2026, 5, 4);
    await _insertSale(
      databaseService,
      productId: colaProductId,
      productName: 'Coca Cola 1L',
      categoryName: 'Drinks',
      quantity: 2,
      unitPriceMinor: 120,
      soldAt: DateTime(2026, 5, 4, 9, 14),
    );
    await _insertSale(
      databaseService,
      productId: milkProductId,
      productName: 'Milk Pack',
      categoryName: 'Dairy',
      quantity: 3,
      unitPriceMinor: 95,
      soldAt: DateTime(2026, 5, 4, 10, 2),
      status: SaleStatus.cancelled,
    );

    final summary = await repository.getArchiveSummaryForDate(
      selectedDate: selectedDate,
    );

    expect(summary.totalRevenueMinor, 240);
    expect(summary.salesCount, 1);
    expect(summary.totalItemsSold, 2);
    expect(summary.cancelledSalesCount, 1);
  });

  test('searches archive rows by product name and sale id', () async {
    final saleId = await _insertSale(
      databaseService,
      productId: colaProductId,
      productName: 'Coca Cola 1L',
      categoryName: 'Drinks',
      quantity: 2,
      unitPriceMinor: 120,
      soldAt: DateTime(2026, 5, 4, 9, 14),
    );
    await _insertSale(
      databaseService,
      productId: milkProductId,
      productName: 'Milk Pack',
      categoryName: 'Dairy',
      quantity: 1,
      unitPriceMinor: 95,
      soldAt: DateTime(2026, 5, 4, 10, 2),
    );

    final productRows = await repository.getSalesForDate(
      selectedDate: DateTime(2026, 5, 4),
      filters: const ArchiveFilters(query: 'cola'),
    );
    final saleIdRows = await repository.getSalesForDate(
      selectedDate: DateTime(2026, 5, 4),
      filters: ArchiveFilters(query: 'S-$saleId'),
    );

    expect(productRows, hasLength(1));
    expect(productRows.single.productNameSnapshot, 'Coca Cola 1L');
    expect(saleIdRows, hasLength(1));
    expect(saleIdRows.single.saleId, saleId);
  });

  test('filters archive rows by barcode, customer name, and status', () async {
    await _insertSale(
      databaseService,
      productId: colaProductId,
      productName: 'Coca Cola 1L',
      categoryName: 'Drinks',
      quantity: 2,
      unitPriceMinor: 120,
      soldAt: DateTime(2026, 5, 4, 9, 14),
      customerId: customerId,
    );
    await _insertSale(
      databaseService,
      productId: milkProductId,
      productName: 'Milk Pack',
      categoryName: 'Dairy',
      quantity: 3,
      unitPriceMinor: 95,
      soldAt: DateTime(2026, 5, 4, 10, 2),
      status: SaleStatus.cancelled,
    );

    final barcodeRows = await repository.getSalesForDate(
      selectedDate: DateTime(2026, 5, 4),
      filters: const ArchiveFilters(query: '613001'),
    );
    final customerRows = await repository.getSalesForDate(
      selectedDate: DateTime(2026, 5, 4),
      filters: const ArchiveFilters(query: 'Ahmed'),
    );
    final activeRows = await repository.getSalesForDate(
      selectedDate: DateTime(2026, 5, 4),
      filters: const ArchiveFilters(status: ArchiveSaleStatusFilter.active),
    );
    final cancelledRows = await repository.getSalesForDate(
      selectedDate: DateTime(2026, 5, 4),
      filters: const ArchiveFilters(status: ArchiveSaleStatusFilter.cancelled),
    );
    final allRows = await repository.getSalesForDate(
      selectedDate: DateTime(2026, 5, 4),
      filters: const ArchiveFilters(status: ArchiveSaleStatusFilter.all),
    );

    expect(barcodeRows.single.barcode, '6130012345678');
    expect(customerRows.single.customerDisplayName, 'Ahmed Benali');
    expect(activeRows, hasLength(1));
    expect(activeRows.single.status, SaleStatus.active);
    expect(cancelledRows, hasLength(1));
    expect(cancelledRows.single.status, SaleStatus.cancelled);
    expect(allRows, hasLength(2));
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
  String? barcode,
}) async {
  final db = await databaseService.open();
  final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
  return db.insert('products', {
    'name': name,
    'category_id': categoryId,
    'barcode': barcode,
    'selling_price_minor': sellingPriceMinor,
    'quantity': quantity,
    'is_active': 1,
    'created_at_ms': nowMs,
    'updated_at_ms': nowMs,
  });
}

Future<int> _insertCustomer(
  SqliteDatabaseService databaseService,
  String name,
) async {
  final db = await databaseService.open();
  final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
  return db.insert('customers', {
    'name': name,
    'is_active': 1,
    'created_at_ms': nowMs,
    'updated_at_ms': nowMs,
  });
}

Future<int> _insertSale(
  SqliteDatabaseService databaseService, {
  required int productId,
  required String productName,
  required String categoryName,
  required int quantity,
  required int unitPriceMinor,
  required DateTime soldAt,
  SaleStatus status = SaleStatus.active,
  int? customerId,
}) async {
  final db = await databaseService.open();
  final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
  final totalAmountMinor = quantity * unitPriceMinor;
  final statusText = switch (status) {
    SaleStatus.active => 'active',
    SaleStatus.cancelled => 'cancelled',
  };
  final saleId = await db.insert('sales', {
    'customer_id': customerId,
    'sold_at_ms': soldAt.toUtc().millisecondsSinceEpoch,
    'total_amount_minor': totalAmountMinor,
    'paid_amount_minor': totalAmountMinor,
    'remaining_amount_minor': 0,
    'payment_status': 'paid',
    'status': statusText,
    'cancel_reason': status == SaleStatus.cancelled ? 'Test cancel' : null,
    'cancelled_at_ms': status == SaleStatus.cancelled ? nowMs : null,
    'created_at_ms': nowMs,
    'updated_at_ms': nowMs,
  });
  await db.insert('sale_items', {
    'sale_id': saleId,
    'product_id': productId,
    'product_name_snapshot': productName,
    'category_name_snapshot': categoryName,
    'quantity_sold': quantity,
    'unit_price_snapshot_minor': unitPriceMinor,
    'purchase_price_snapshot_minor': null,
    'total_amount_minor': totalAmountMinor,
  });
  return saleId;
}
