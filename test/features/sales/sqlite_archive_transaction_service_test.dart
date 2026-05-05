import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/core/database/sqlite_database_service.dart';
import 'package:nove_store_manegement/core/storage/app_paths.dart';
import 'package:nove_store_manegement/features/sales/data/sqlite_sale_repository.dart';
import 'package:nove_store_manegement/features/sales/data/sqlite_sale_transaction_service.dart';
import 'package:nove_store_manegement/features/sales/domain/archive_sale_requests.dart';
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
    tempDirectory = await Directory.systemTemp.createTemp(
      'nove_archive_tx_test_',
    );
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
    categoryId = await _insertCategory(databaseService, 'Drinks');
    productId = await _insertProduct(
      databaseService,
      categoryId: categoryId,
      name: 'Coca Cola 1L',
      purchasePriceMinor: 80,
      sellingPriceMinor: 120,
      quantity: 10,
    );
    soldAtMs = DateTime(2026, 5, 3, 14, 30).toUtc().millisecondsSinceEpoch;
  });

  tearDown(() async {
    await databaseService.close();
    await tempDirectory.delete(recursive: true);
  });

  test(
    'add old sale decreases stock and appears on selected archive date',
    () async {
      final sale = await transactionService.addSaleToArchiveDate(
        AddArchiveSaleRequest(
          productId: productId,
          quantity: 2,
          unitPriceMinor: 125,
          soldAtMs: soldAtMs,
        ),
      );

      final rows = await repository.getSalesForDate(
        selectedDate: DateTime(2026, 5, 3),
      );

      expect(sale.totalAmountMinor, 250);
      expect(sale.item.productNameSnapshot, 'Coca Cola 1L');
      expect(sale.item.categoryNameSnapshot, 'Drinks');
      expect(sale.item.unitPriceSnapshotMinor, 125);
      expect(sale.item.purchasePriceSnapshotMinor, 80);
      expect(await _productQuantity(databaseService, productId), 8);
      expect(rows.single.saleId, sale.id);
    },
  );

  test(
    'add old sale rejects insufficient stock without stock change',
    () async {
      expect(
        () => transactionService.addSaleToArchiveDate(
          AddArchiveSaleRequest(
            productId: productId,
            quantity: 11,
            unitPriceMinor: 120,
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

  test(
    'edit archived sale increasing quantity decreases stock by difference',
    () async {
      final sale = await _createArchiveSale(
        transactionService,
        productId: productId,
        soldAtMs: soldAtMs,
        quantity: 2,
      );

      final edited = await transactionService.editArchivedSale(
        EditArchivedSaleRequest(
          saleId: sale.id,
          quantity: 5,
          unitPriceMinor: 120,
        ),
      );

      expect(edited.item.quantitySold, 5);
      expect(edited.totalAmountMinor, 600);
      expect(await _productQuantity(databaseService, productId), 5);
    },
  );

  test(
    'edit archived sale decreasing quantity restores stock by difference',
    () async {
      final sale = await _createArchiveSale(
        transactionService,
        productId: productId,
        soldAtMs: soldAtMs,
        quantity: 5,
      );

      final edited = await transactionService.editArchivedSale(
        EditArchivedSaleRequest(
          saleId: sale.id,
          quantity: 2,
          unitPriceMinor: 120,
        ),
      );

      expect(edited.item.quantitySold, 2);
      expect(edited.totalAmountMinor, 240);
      expect(await _productQuantity(databaseService, productId), 8);
    },
  );

  test('edit archived sale price only does not change stock', () async {
    final sale = await _createArchiveSale(
      transactionService,
      productId: productId,
      soldAtMs: soldAtMs,
      quantity: 2,
    );

    final edited = await transactionService.editArchivedSale(
      EditArchivedSaleRequest(
        saleId: sale.id,
        quantity: 2,
        unitPriceMinor: 150,
      ),
    );

    expect(edited.item.unitPriceSnapshotMinor, 150);
    expect(edited.totalAmountMinor, 300);
    expect(await _productQuantity(databaseService, productId), 8);
  });

  test('cancel archived sale marks cancelled and restores stock', () async {
    final sale = await _createArchiveSale(
      transactionService,
      productId: productId,
      soldAtMs: soldAtMs,
      quantity: 3,
    );

    final cancelled = await transactionService.cancelArchivedSale(
      CancelArchivedSaleRequest(
        saleId: sale.id,
        reason: 'Wrong archived quantity',
        cancelledAtMs: DateTime(2026, 5, 4).toUtc().millisecondsSinceEpoch,
      ),
    );

    expect(cancelled.status, SaleStatus.cancelled);
    expect(cancelled.cancelReason, 'Wrong archived quantity');
    expect(await _productQuantity(databaseService, productId), 10);
  });

  test('cancel reason is required', () async {
    final sale = await _createArchiveSale(
      transactionService,
      productId: productId,
      soldAtMs: soldAtMs,
      quantity: 1,
    );

    expect(
      () => transactionService.cancelArchivedSale(
        CancelArchivedSaleRequest(saleId: sale.id, reason: '   '),
      ),
      throwsA(
        isA<SaleFailure>().having(
          (error) => error.message,
          'message',
          'Cancel reason is required.',
        ),
      ),
    );
  });

  test('cancelled sale cannot be edited or cancelled again', () async {
    final sale = await _createArchiveSale(
      transactionService,
      productId: productId,
      soldAtMs: soldAtMs,
      quantity: 1,
    );
    await transactionService.cancelArchivedSale(
      CancelArchivedSaleRequest(saleId: sale.id, reason: 'Test cancel'),
    );

    expect(
      () => transactionService.editArchivedSale(
        EditArchivedSaleRequest(
          saleId: sale.id,
          quantity: 2,
          unitPriceMinor: 120,
        ),
      ),
      throwsA(
        isA<SaleFailure>().having(
          (error) => error.message,
          'message',
          'Cancelled sale cannot be edited.',
        ),
      ),
    );
    expect(
      () => transactionService.cancelArchivedSale(
        CancelArchivedSaleRequest(saleId: sale.id, reason: 'Again'),
      ),
      throwsA(
        isA<SaleFailure>().having(
          (error) => error.message,
          'message',
          'Sale is already cancelled.',
        ),
      ),
    );
  });
}

Future<Sale> _createArchiveSale(
  SqliteSaleTransactionService transactionService, {
  required int productId,
  required int soldAtMs,
  required int quantity,
}) {
  return transactionService.addSaleToArchiveDate(
    AddArchiveSaleRequest(
      productId: productId,
      quantity: quantity,
      unitPriceMinor: 120,
      soldAtMs: soldAtMs,
    ),
  );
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
