import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/core/database/sqlite_database_service.dart';
import 'package:nove_store_manegement/core/storage/app_paths.dart';
import 'package:nove_store_manegement/features/products/data/sqlite_product_repository.dart';
import 'package:nove_store_manegement/features/products/domain/product.dart';
import 'package:nove_store_manegement/features/products/domain/product_filters.dart';
import 'package:nove_store_manegement/features/products/domain/product_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDirectory;
  late SqliteDatabaseService databaseService;
  late SqliteProductRepository repository;
  late int categoryId;

  setUp(() async {
    sqfliteFfiInit();
    tempDirectory = await Directory.systemTemp.createTemp(
      'nove_products_test_',
    );
    databaseService = SqliteDatabaseService(
      appPathService: AppPathService(
        documentsDirectory: () async => tempDirectory,
      ),
      databaseFactory: databaseFactoryFfi,
    );
    repository = SqliteProductRepository(databaseService: databaseService);
    categoryId = await _insertCategory(databaseService, 'Beverages');
  });

  tearDown(() async {
    await databaseService.close();
    await tempDirectory.delete(recursive: true);
  });

  test('creates product', () async {
    final product = await repository.createProduct(
      ProductInput(
        name: '  Coca Cola 1L  ',
        categoryId: categoryId,
        barcode: ' 5449000000996 ',
        purchasePriceMinor: 4500,
        sellingPriceMinor: 6000,
        quantity: 48,
        imagePath: 'cola.png',
      ),
    );

    expect(product.id, greaterThan(0));
    expect(product.name, 'Coca Cola 1L');
    expect(product.categoryName, 'Beverages');
    expect(product.barcode, '5449000000996');
    expect(product.purchasePriceMinor, 4500);
    expect(product.sellingPriceMinor, 6000);
    expect(product.quantity, 48);
    expect(product.imagePath, 'cola.png');
    expect(product.isActive, isTrue);
    expect(product.stockStatus, ProductStockStatus.inStock);
  });

  test('normalizes empty barcode to null', () async {
    final product = await repository.createProduct(
      ProductInput(
        name: 'Bread',
        categoryId: categoryId,
        barcode: '   ',
        sellingPriceMinor: 1500,
        quantity: 120,
      ),
    );

    expect(product.barcode, isNull);
  });

  test('rejects duplicate barcode', () async {
    await repository.createProduct(
      ProductInput(
        name: 'Coca Cola 1L',
        categoryId: categoryId,
        barcode: '5449000000996',
        sellingPriceMinor: 6000,
        quantity: 48,
      ),
    );

    expect(
      () => repository.createProduct(
        ProductInput(
          name: 'Coca Cola 2L',
          categoryId: categoryId,
          barcode: '5449000000996',
          sellingPriceMinor: 12000,
          quantity: 12,
        ),
      ),
      throwsA(
        isA<ProductFailure>().having(
          (error) => error.message,
          'message',
          'Product barcode already exists.',
        ),
      ),
    );
  });

  test('updates product', () async {
    final product = await repository.createProduct(
      ProductInput(
        name: 'Milk',
        categoryId: categoryId,
        sellingPriceMinor: 9000,
        quantity: 4,
      ),
    );

    final updated = await repository.updateProduct(
      productId: product.id,
      input: ProductInput(
        name: 'Milk Pack',
        categoryId: categoryId,
        sellingPriceMinor: 9500,
        quantity: 8,
        isActive: false,
      ),
    );

    expect(updated.name, 'Milk Pack');
    expect(updated.sellingPriceMinor, 9500);
    expect(updated.quantity, 8);
    expect(updated.isActive, isFalse);
  });

  test('filters and searches products', () async {
    final bakeryId = await _insertCategory(databaseService, 'Bakery');
    await repository.createProduct(
      ProductInput(
        name: 'Coca Cola 1L',
        categoryId: categoryId,
        barcode: '5449000000996',
        sellingPriceMinor: 6000,
        quantity: 48,
      ),
    );
    await repository.createProduct(
      ProductInput(
        name: 'Bread',
        categoryId: bakeryId,
        barcode: '2100000000042',
        sellingPriceMinor: 1500,
        quantity: 0,
      ),
    );

    final searchResults = await repository.searchProducts('bak');
    final outOfStock = await repository.getProducts(
      filters: const ProductFilters(
        stockStatus: ProductStockStatusFilter.outOfStock,
      ),
    );
    final categoryResults = await repository.getProducts(
      filters: ProductFilters(categoryId: bakeryId),
    );

    expect(searchResults.map((product) => product.name), ['Bread']);
    expect(outOfStock.single.name, 'Bread');
    expect(categoryResults.single.name, 'Bread');
  });

  test('deactivates product', () async {
    final product = await repository.createProduct(
      ProductInput(
        name: 'Seasonal Cookies',
        categoryId: categoryId,
        sellingPriceMinor: 13000,
        quantity: 0,
      ),
    );

    final deactivated = await repository.deactivateProduct(product.id);

    expect(deactivated.isActive, isFalse);
  });

  test('deletes product with no sales history', () async {
    final product = await repository.createProduct(
      ProductInput(
        name: 'Detergent',
        categoryId: categoryId,
        sellingPriceMinor: 45000,
        quantity: 5,
      ),
    );

    final canDelete = await repository.canHardDeleteProduct(product.id);
    final deleted = await repository.deleteProductIfSafe(product.id);
    final products = await repository.getProducts();

    expect(canDelete, isTrue);
    expect(deleted, isTrue);
    expect(products, isEmpty);
  });

  test(
    'product with sale items cannot be hard deleted and can be deactivated',
    () async {
      final product = await repository.createProduct(
        ProductInput(
          name: 'Milk Pack',
          categoryId: categoryId,
          sellingPriceMinor: 9500,
          quantity: 8,
        ),
      );
      await _insertSaleItemForProduct(databaseService, product);

      final canDelete = await repository.canHardDeleteProduct(product.id);
      final deleted = await repository.deleteProductIfSafe(product.id);
      final deactivated = await repository.deactivateProduct(product.id);

      expect(canDelete, isFalse);
      expect(deleted, isFalse);
      expect(deactivated.isActive, isFalse);
    },
  );

  test('validates required and non-negative fields', () async {
    expect(
      () => repository.createProduct(
        ProductInput(
          name: ' ',
          categoryId: categoryId,
          sellingPriceMinor: 100,
          quantity: 1,
        ),
      ),
      throwsA(isA<ProductFailure>()),
    );
    expect(
      () => repository.createProduct(
        const ProductInput(
          name: 'Bad Product',
          categoryId: 0,
          sellingPriceMinor: 100,
          quantity: 1,
        ),
      ),
      throwsA(isA<ProductFailure>()),
    );
    expect(
      () => repository.createProduct(
        ProductInput(
          name: 'Bad Product',
          categoryId: categoryId,
          sellingPriceMinor: -1,
          quantity: 1,
        ),
      ),
      throwsA(isA<ProductFailure>()),
    );
    expect(
      () => repository.createProduct(
        ProductInput(
          name: 'Bad Product',
          categoryId: categoryId,
          sellingPriceMinor: 100,
          quantity: -1,
        ),
      ),
      throwsA(isA<ProductFailure>()),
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

Future<void> _insertSaleItemForProduct(
  SqliteDatabaseService databaseService,
  Product product,
) async {
  final db = await databaseService.open();
  final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
  final saleId = await db.insert('sales', {
    'sold_at_ms': nowMs,
    'total_amount_minor': product.sellingPriceMinor,
    'paid_amount_minor': product.sellingPriceMinor,
    'remaining_amount_minor': 0,
    'payment_status': 'paid',
    'status': 'active',
    'created_at_ms': nowMs,
    'updated_at_ms': nowMs,
  });
  await db.insert('sale_items', {
    'sale_id': saleId,
    'product_id': product.id,
    'product_name_snapshot': product.name,
    'category_name_snapshot': product.categoryName,
    'quantity_sold': 1,
    'unit_price_snapshot_minor': product.sellingPriceMinor,
    'purchase_price_snapshot_minor': product.purchasePriceMinor,
    'total_amount_minor': product.sellingPriceMinor,
  });
}
