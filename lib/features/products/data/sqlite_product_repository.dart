import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../core/database/sqlite_database_service.dart';
import '../domain/product.dart';
import '../domain/product_filters.dart';
import '../domain/product_repository.dart';

class SqliteProductRepository implements ProductRepository {
  const SqliteProductRepository({
    required SqliteDatabaseService databaseService,
  }) : _databaseService = databaseService;

  final SqliteDatabaseService _databaseService;

  @override
  Future<List<Product>> getProducts({
    ProductFilters filters = const ProductFilters(),
  }) async {
    final db = await _databaseService.open();
    final lowStockThreshold = await _defaultLowStockThreshold(db);
    final query = _ProductQueryBuilder(filters, lowStockThreshold);
    final rows = await db.rawQuery(query.sql, query.args);
    return rows.map((row) => _productFromRow(row, lowStockThreshold)).toList();
  }

  @override
  Future<List<Product>> searchProducts(String query) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) {
      return getProducts();
    }

    final db = await _databaseService.open();
    final lowStockThreshold = await _defaultLowStockThreshold(db);
    final rows = await db.rawQuery(_productSearchQuery, [
      '%$trimmedQuery%',
      '%$trimmedQuery%',
      '%$trimmedQuery%',
    ]);
    return rows.map((row) => _productFromRow(row, lowStockThreshold)).toList();
  }

  @override
  Future<Product> getProductById(int productId) async {
    final db = await _databaseService.open();
    final lowStockThreshold = await _defaultLowStockThreshold(db);
    final rows = await db.rawQuery(_productByIdQuery, [productId]);
    if (rows.isEmpty) {
      throw const ProductFailure('Product was not found.');
    }
    return _productFromRow(rows.first, lowStockThreshold);
  }

  @override
  Future<Product> getProductDetailsData(int productId) {
    return getProductById(productId);
  }

  @override
  Future<Product> createProduct(ProductInput input) async {
    final values = _validatedValues(input);
    final db = await _databaseService.open();
    final nowMs = _nowMs();

    try {
      final id = await db.insert('products', {
        ...values,
        'created_at_ms': nowMs,
        'updated_at_ms': nowMs,
      });
      return getProductById(id);
    } on DatabaseException catch (error) {
      throw _productFailureFromDatabaseException(error);
    }
  }

  @override
  Future<Product> updateProduct({
    required int productId,
    required ProductInput input,
  }) async {
    final values = _validatedValues(input);
    final db = await _databaseService.open();

    try {
      final updatedCount = await db.update(
        'products',
        {...values, 'updated_at_ms': _nowMs()},
        where: 'product_id = ?',
        whereArgs: [productId],
      );
      if (updatedCount == 0) {
        throw const ProductFailure('Product was not found.');
      }
      return getProductById(productId);
    } on DatabaseException catch (error) {
      throw _productFailureFromDatabaseException(error);
    }
  }

  @override
  Future<bool> canHardDeleteProduct(int productId) async {
    final db = await _databaseService.open();
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS sales_count FROM sale_items WHERE product_id = ?',
      [productId],
    );
    return rows.first['sales_count'] == 0;
  }

  @override
  Future<bool> deleteProductIfSafe(int productId) async {
    final db = await _databaseService.open();
    if (!await canHardDeleteProduct(productId)) {
      return false;
    }
    final deletedCount = await db.delete(
      'products',
      where: 'product_id = ?',
      whereArgs: [productId],
    );
    return deletedCount > 0;
  }

  @override
  Future<Product> deactivateProduct(int productId) async {
    final db = await _databaseService.open();
    final updatedCount = await db.update(
      'products',
      {'is_active': 0, 'updated_at_ms': _nowMs()},
      where: 'product_id = ?',
      whereArgs: [productId],
    );
    if (updatedCount == 0) {
      throw const ProductFailure('Product was not found.');
    }
    return getProductById(productId);
  }

  Map<String, Object?> _validatedValues(ProductInput input) {
    final name = input.trimmedName;
    if (name.isEmpty) {
      throw const ProductFailure('Product name is required.');
    }
    if (input.categoryId <= 0) {
      throw const ProductFailure('Product category is required.');
    }
    if (input.purchasePriceMinor != null && input.purchasePriceMinor! < 0) {
      throw const ProductFailure('Purchase price cannot be negative.');
    }
    if (input.sellingPriceMinor < 0) {
      throw const ProductFailure('Selling price cannot be negative.');
    }
    if (input.quantity < 0) {
      throw const ProductFailure('Quantity cannot be negative.');
    }

    return {
      'name': name,
      'category_id': input.categoryId,
      'barcode': input.normalizedBarcode,
      'purchase_price_minor': input.purchasePriceMinor,
      'selling_price_minor': input.sellingPriceMinor,
      'quantity': input.quantity,
      'image_path': input.normalizedImagePath,
      'is_active': input.isActive ? 1 : 0,
    };
  }

  ProductFailure _productFailureFromDatabaseException(DatabaseException error) {
    final message = error.toString().toLowerCase();
    if (message.contains('idx_products_barcode_unique') ||
        message.contains('unique constraint')) {
      return const ProductFailure('Product barcode already exists.');
    }
    if (message.contains('foreign key')) {
      return const ProductFailure('Product category was not found.');
    }
    return const ProductFailure('Could not save product.');
  }

  Product _productFromRow(Map<String, Object?> row, int lowStockThreshold) {
    final quantity = row['quantity'] as int;
    return Product(
      id: row['product_id'] as int,
      name: row['name'] as String,
      categoryId: row['category_id'] as int,
      categoryName: row['category_name'] as String,
      barcode: row['barcode'] as String?,
      purchasePriceMinor: row['purchase_price_minor'] as int?,
      sellingPriceMinor: row['selling_price_minor'] as int,
      quantity: quantity,
      imagePath: row['image_path'] as String?,
      isActive: (row['is_active'] as int) == 1,
      createdAtMs: row['created_at_ms'] as int,
      updatedAtMs: row['updated_at_ms'] as int,
      stockStatus: _stockStatus(quantity, lowStockThreshold),
    );
  }

  Future<int> _defaultLowStockThreshold(Database db) async {
    final rows = await db.query(
      'settings',
      columns: ['default_low_stock_threshold'],
      where: 'settings_id = 1',
      limit: 1,
    );
    return rows.first['default_low_stock_threshold'] as int;
  }

  ProductStockStatus _stockStatus(int quantity, int lowStockThreshold) {
    if (quantity == 0) {
      return ProductStockStatus.outOfStock;
    }
    if (quantity <= lowStockThreshold) {
      return ProductStockStatus.lowStock;
    }
    return ProductStockStatus.inStock;
  }

  int _nowMs() => DateTime.now().toUtc().millisecondsSinceEpoch;
}

class _ProductQueryBuilder {
  _ProductQueryBuilder(this.filters, this.lowStockThreshold);

  final ProductFilters filters;
  final int lowStockThreshold;
  final List<Object?> args = [];

  String get sql {
    final where = <String>[];

    void addCondition(String condition, Object? arg) {
      where.add(condition);
      args.add(arg);
    }

    final nameQuery = filters.nameQuery?.trim();
    if (nameQuery != null && nameQuery.isNotEmpty) {
      addCondition('p.name LIKE ? COLLATE NOCASE', '%$nameQuery%');
    }

    final barcodeQuery = filters.barcodeQuery?.trim();
    if (barcodeQuery != null && barcodeQuery.isNotEmpty) {
      addCondition('p.barcode LIKE ? COLLATE NOCASE', '%$barcodeQuery%');
    }

    if (filters.categoryId != null) {
      addCondition('p.category_id = ?', filters.categoryId);
    }
    if (filters.sellingPriceMinMinor != null) {
      addCondition('p.selling_price_minor >= ?', filters.sellingPriceMinMinor);
    }
    if (filters.sellingPriceMaxMinor != null) {
      addCondition('p.selling_price_minor <= ?', filters.sellingPriceMaxMinor);
    }
    if (filters.purchasePriceMinMinor != null) {
      addCondition(
        'p.purchase_price_minor >= ?',
        filters.purchasePriceMinMinor,
      );
    }
    if (filters.purchasePriceMaxMinor != null) {
      addCondition(
        'p.purchase_price_minor <= ?',
        filters.purchasePriceMaxMinor,
      );
    }
    if (filters.quantityMin != null) {
      addCondition('p.quantity >= ?', filters.quantityMin);
    }
    if (filters.quantityMax != null) {
      addCondition('p.quantity <= ?', filters.quantityMax);
    }

    switch (filters.stockStatus) {
      case ProductStockStatusFilter.all:
        break;
      case ProductStockStatusFilter.inStock:
        addCondition('p.quantity > ?', lowStockThreshold);
      case ProductStockStatusFilter.lowStock:
        where.add('p.quantity > 0 AND p.quantity <= ?');
        args.add(lowStockThreshold);
      case ProductStockStatusFilter.outOfStock:
        where.add('p.quantity = 0');
    }

    switch (filters.activeStatus) {
      case ProductActiveStatusFilter.all:
        break;
      case ProductActiveStatusFilter.active:
        where.add('p.is_active = 1');
      case ProductActiveStatusFilter.inactive:
        where.add('p.is_active = 0');
    }

    final whereClause = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    return '''
      SELECT $_productSelectColumns
      FROM products p
      INNER JOIN categories c ON c.category_id = p.category_id
      $whereClause
      ORDER BY p.name COLLATE NOCASE ASC
    ''';
  }
}

const _productSelectColumns = '''
  p.product_id,
  p.name,
  p.category_id,
  c.name AS category_name,
  p.barcode,
  p.purchase_price_minor,
  p.selling_price_minor,
  p.quantity,
  p.image_path,
  p.is_active,
  p.created_at_ms,
  p.updated_at_ms
''';

const _productByIdQuery =
    '''
  SELECT $_productSelectColumns
  FROM products p
  INNER JOIN categories c ON c.category_id = p.category_id
  WHERE p.product_id = ?
''';

const _productSearchQuery =
    '''
  SELECT $_productSelectColumns
  FROM products p
  INNER JOIN categories c ON c.category_id = p.category_id
  WHERE
    p.name LIKE ? COLLATE NOCASE OR
    p.barcode LIKE ? COLLATE NOCASE OR
    c.name LIKE ? COLLATE NOCASE
  ORDER BY p.name COLLATE NOCASE ASC
''';
