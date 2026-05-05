import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../core/database/sqlite_database_service.dart';
import '../domain/archive_sale_requests.dart';
import '../domain/create_customer_sale_request.dart';
import '../domain/create_sale_request.dart';
import '../domain/sale.dart';
import '../domain/sale_repository.dart';
import '../domain/sale_transaction_service.dart';

class SqliteSaleTransactionService implements SaleTransactionService {
  const SqliteSaleTransactionService({
    required SqliteDatabaseService databaseService,
    required SaleRepository saleRepository,
  }) : _databaseService = databaseService,
       _saleRepository = saleRepository;

  final SqliteDatabaseService _databaseService;
  final SaleRepository _saleRepository;

  @override
  Future<Sale> createNormalSale(CreateSaleRequest request) async {
    _validateRequest(request);

    final db = await _databaseService.open();
    late final int saleId;

    try {
      await db.transaction((txn) async {
        final product = await _loadProductSnapshot(txn, request.productId);
        _validateProductForSale(product, request);

        final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
        final soldAtMs = request.soldAtMs ?? nowMs;
        final totalAmountMinor = request.quantity * request.unitPriceMinor;

        saleId = await txn.insert('sales', {
          'customer_id': null,
          'sold_at_ms': soldAtMs,
          'total_amount_minor': totalAmountMinor,
          'paid_amount_minor': totalAmountMinor,
          'remaining_amount_minor': 0,
          'payment_status': 'paid',
          'status': 'active',
          'created_at_ms': nowMs,
          'updated_at_ms': nowMs,
        });

        await txn.insert('sale_items', {
          'sale_id': saleId,
          'product_id': product.productId,
          'product_name_snapshot': product.productName,
          'category_name_snapshot': product.categoryName,
          'quantity_sold': request.quantity,
          'unit_price_snapshot_minor': request.unitPriceMinor,
          'purchase_price_snapshot_minor': product.purchasePriceMinor,
          'total_amount_minor': totalAmountMinor,
        });

        final updatedCount = await txn.update(
          'products',
          {
            'quantity': product.quantity - request.quantity,
            'updated_at_ms': nowMs,
          },
          where: 'product_id = ? AND quantity >= ?',
          whereArgs: [product.productId, request.quantity],
        );
        if (updatedCount == 0) {
          throw const SaleFailure('Not enough stock available.');
        }
      });

      return _saleRepository.getSaleById(saleId);
    } on SaleFailure {
      rethrow;
    } on DatabaseException {
      throw const SaleFailure('Could not create sale.');
    }
  }

  @override
  Future<Sale> createCustomerSale(CreateCustomerSaleRequest request) async {
    _validateCustomerSaleRequest(request);

    final db = await _databaseService.open();
    late final int saleId;

    try {
      await db.transaction((txn) async {
        final customer = await _loadCustomerSnapshot(txn, request.customerId);
        _validateCustomerForSale(customer);

        final product = await _loadProductSnapshot(txn, request.productId);
        _validateProductForCustomerSale(product, request);

        final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
        final soldAtMs = request.soldAtMs ?? nowMs;
        final totalAmountMinor = request.quantity * request.unitPriceMinor;
        final remainingAmountMinor = totalAmountMinor - request.paidAmountMinor;
        final paymentStatus = _paymentStatus(
          paidAmountMinor: request.paidAmountMinor,
          remainingAmountMinor: remainingAmountMinor,
        );

        saleId = await txn.insert('sales', {
          'customer_id': customer.customerId,
          'sold_at_ms': soldAtMs,
          'total_amount_minor': totalAmountMinor,
          'paid_amount_minor': request.paidAmountMinor,
          'remaining_amount_minor': remainingAmountMinor,
          'payment_status': paymentStatus,
          'status': 'active',
          'created_at_ms': nowMs,
          'updated_at_ms': nowMs,
        });

        await txn.insert('sale_items', {
          'sale_id': saleId,
          'product_id': product.productId,
          'product_name_snapshot': product.productName,
          'category_name_snapshot': product.categoryName,
          'quantity_sold': request.quantity,
          'unit_price_snapshot_minor': request.unitPriceMinor,
          'purchase_price_snapshot_minor': product.purchasePriceMinor,
          'total_amount_minor': totalAmountMinor,
        });

        await _decreaseStock(
          txn,
          productId: product.productId,
          quantity: request.quantity,
          nowMs: nowMs,
        );
      });

      return _saleRepository.getSaleById(saleId);
    } on SaleFailure {
      rethrow;
    } on DatabaseException {
      throw const SaleFailure('Could not create customer sale.');
    }
  }

  @override
  Future<Sale> addSaleToArchiveDate(AddArchiveSaleRequest request) async {
    _validateArchiveAddRequest(request);

    final db = await _databaseService.open();
    late final int saleId;

    try {
      await db.transaction((txn) async {
        final product = await _loadProductSnapshot(txn, request.productId);
        _validateProductForArchiveAdd(product, request);

        final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
        final totalAmountMinor = request.quantity * request.unitPriceMinor;

        saleId = await txn.insert('sales', {
          'customer_id': null,
          'sold_at_ms': request.soldAtMs,
          'total_amount_minor': totalAmountMinor,
          'paid_amount_minor': totalAmountMinor,
          'remaining_amount_minor': 0,
          'payment_status': 'paid',
          'status': 'active',
          'created_at_ms': nowMs,
          'updated_at_ms': nowMs,
        });

        await txn.insert('sale_items', {
          'sale_id': saleId,
          'product_id': product.productId,
          'product_name_snapshot': product.productName,
          'category_name_snapshot': product.categoryName,
          'quantity_sold': request.quantity,
          'unit_price_snapshot_minor': request.unitPriceMinor,
          'purchase_price_snapshot_minor': product.purchasePriceMinor,
          'total_amount_minor': totalAmountMinor,
        });

        await _decreaseStock(
          txn,
          productId: product.productId,
          quantity: request.quantity,
          nowMs: nowMs,
        );
      });

      return _saleRepository.getSaleById(saleId);
    } on SaleFailure {
      rethrow;
    } on DatabaseException {
      throw const SaleFailure('Could not add sale to archive.');
    }
  }

  @override
  Future<Sale> editArchivedSale(EditArchivedSaleRequest request) async {
    _validateArchivedEditRequest(request);

    final db = await _databaseService.open();

    try {
      await db.transaction((txn) async {
        final sale = await _loadArchiveSaleSnapshot(txn, request.saleId);
        _validateActiveArchiveSale(sale, edit: true);

        final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
        final quantityDifference = request.quantity - sale.quantitySold;

        if (quantityDifference > 0) {
          await _decreaseStock(
            txn,
            productId: sale.productId,
            quantity: quantityDifference,
            nowMs: nowMs,
          );
        } else if (quantityDifference < 0) {
          await _restoreStock(
            txn,
            productId: sale.productId,
            quantity: -quantityDifference,
            nowMs: nowMs,
          );
        }

        final totalAmountMinor = request.quantity * request.unitPriceMinor;
        await txn.update(
          'sale_items',
          {
            'quantity_sold': request.quantity,
            'unit_price_snapshot_minor': request.unitPriceMinor,
            'total_amount_minor': totalAmountMinor,
          },
          where: 'sale_item_id = ?',
          whereArgs: [sale.saleItemId],
        );
        await txn.update(
          'sales',
          {
            'total_amount_minor': totalAmountMinor,
            'paid_amount_minor': totalAmountMinor,
            'remaining_amount_minor': 0,
            'payment_status': 'paid',
            'updated_at_ms': nowMs,
          },
          where: 'sale_id = ?',
          whereArgs: [request.saleId],
        );
      });

      return _saleRepository.getSaleById(request.saleId);
    } on SaleFailure {
      rethrow;
    } on DatabaseException {
      throw const SaleFailure('Could not edit archived sale.');
    }
  }

  @override
  Future<Sale> cancelArchivedSale(CancelArchivedSaleRequest request) async {
    final reason = request.reason.trim();
    if (reason.isEmpty) {
      throw const SaleFailure('Cancel reason is required.');
    }

    final db = await _databaseService.open();

    try {
      await db.transaction((txn) async {
        final sale = await _loadArchiveSaleSnapshot(txn, request.saleId);
        _validateActiveArchiveSale(sale, edit: false);

        final nowMs =
            request.cancelledAtMs ??
            DateTime.now().toUtc().millisecondsSinceEpoch;
        await txn.update(
          'sales',
          {
            'status': 'cancelled',
            'cancel_reason': reason,
            'cancelled_at_ms': nowMs,
            'updated_at_ms': nowMs,
          },
          where: 'sale_id = ? AND status = ?',
          whereArgs: [request.saleId, 'active'],
        );
        await _restoreStock(
          txn,
          productId: sale.productId,
          quantity: sale.quantitySold,
          nowMs: nowMs,
        );
      });

      return _saleRepository.getSaleById(request.saleId);
    } on SaleFailure {
      rethrow;
    } on DatabaseException {
      throw const SaleFailure('Could not cancel archived sale.');
    }
  }

  void _validateRequest(CreateSaleRequest request) {
    if (request.quantity <= 0) {
      throw const SaleFailure('Quantity must be greater than 0.');
    }
    if (request.unitPriceMinor < 0) {
      throw const SaleFailure('Sale price cannot be negative.');
    }
  }

  void _validateCustomerSaleRequest(CreateCustomerSaleRequest request) {
    if (request.quantity <= 0) {
      throw const SaleFailure('Quantity must be greater than 0.');
    }
    if (request.unitPriceMinor < 0) {
      throw const SaleFailure('Sale price cannot be negative.');
    }
    if (request.paidAmountMinor < 0) {
      throw const SaleFailure('Paid amount cannot be negative.');
    }
    final totalAmountMinor = request.quantity * request.unitPriceMinor;
    if (request.paidAmountMinor > totalAmountMinor) {
      throw const SaleFailure('Paid amount cannot exceed total.');
    }
  }

  void _validateArchiveAddRequest(AddArchiveSaleRequest request) {
    if (request.quantity <= 0) {
      throw const SaleFailure('Quantity must be greater than 0.');
    }
    if (request.unitPriceMinor < 0) {
      throw const SaleFailure('Sale price cannot be negative.');
    }
  }

  void _validateArchivedEditRequest(EditArchivedSaleRequest request) {
    if (request.quantity <= 0) {
      throw const SaleFailure('Quantity must be greater than 0.');
    }
    if (request.unitPriceMinor < 0) {
      throw const SaleFailure('Sale price cannot be negative.');
    }
  }

  Future<_ProductSnapshot> _loadProductSnapshot(
    Transaction txn,
    int productId,
  ) async {
    final rows = await txn.rawQuery(_productSnapshotQuery, [productId]);
    if (rows.isEmpty) {
      throw const SaleFailure('Product was not found.');
    }
    final row = rows.first;
    return _ProductSnapshot(
      productId: row['product_id'] as int,
      productName: row['product_name'] as String,
      categoryName: row['category_name'] as String,
      purchasePriceMinor: row['purchase_price_minor'] as int?,
      quantity: row['quantity'] as int,
      isActive: (row['is_active'] as int) == 1,
    );
  }

  Future<_CustomerSnapshot> _loadCustomerSnapshot(
    Transaction txn,
    int customerId,
  ) async {
    final rows = await txn.query(
      'customers',
      columns: ['customer_id', 'is_active'],
      where: 'customer_id = ?',
      whereArgs: [customerId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const SaleFailure('Customer was not found.');
    }
    final row = rows.first;
    return _CustomerSnapshot(
      customerId: row['customer_id'] as int,
      isActive: (row['is_active'] as int) == 1,
    );
  }

  void _validateProductForSale(
    _ProductSnapshot product,
    CreateSaleRequest request,
  ) {
    if (!product.isActive) {
      throw const SaleFailure('Product is inactive.');
    }
    if (request.quantity > product.quantity) {
      throw const SaleFailure('Not enough stock available.');
    }
  }

  void _validateProductForArchiveAdd(
    _ProductSnapshot product,
    AddArchiveSaleRequest request,
  ) {
    if (!product.isActive) {
      throw const SaleFailure('Product is inactive.');
    }
    if (request.quantity > product.quantity) {
      throw const SaleFailure('Not enough stock available.');
    }
  }

  void _validateCustomerForSale(_CustomerSnapshot customer) {
    if (!customer.isActive) {
      throw const SaleFailure('Customer is inactive.');
    }
  }

  void _validateProductForCustomerSale(
    _ProductSnapshot product,
    CreateCustomerSaleRequest request,
  ) {
    if (!product.isActive) {
      throw const SaleFailure('Product is inactive.');
    }
    if (request.quantity > product.quantity) {
      throw const SaleFailure('Not enough stock available.');
    }
  }

  String _paymentStatus({
    required int paidAmountMinor,
    required int remainingAmountMinor,
  }) {
    if (remainingAmountMinor == 0) {
      return 'paid';
    }
    if (paidAmountMinor > 0) {
      return 'partial';
    }
    return 'unpaid';
  }

  Future<_ArchiveSaleSnapshot> _loadArchiveSaleSnapshot(
    Transaction txn,
    int saleId,
  ) async {
    final rows = await txn.rawQuery(_archiveSaleSnapshotQuery, [saleId]);
    if (rows.isEmpty) {
      throw const SaleFailure('Sale was not found.');
    }
    final row = rows.first;
    return _ArchiveSaleSnapshot(
      saleId: row['sale_id'] as int,
      saleItemId: row['sale_item_id'] as int,
      productId: row['product_id'] as int,
      status: row['status'] as String,
      quantitySold: row['quantity_sold'] as int,
    );
  }

  void _validateActiveArchiveSale(
    _ArchiveSaleSnapshot sale, {
    required bool edit,
  }) {
    if (sale.status == 'cancelled') {
      throw SaleFailure(
        edit
            ? 'Cancelled sale cannot be edited.'
            : 'Sale is already cancelled.',
      );
    }
  }

  Future<void> _decreaseStock(
    Transaction txn, {
    required int productId,
    required int quantity,
    required int nowMs,
  }) async {
    final updatedCount = await txn.rawUpdate(
      '''
      UPDATE products
      SET quantity = quantity - ?, updated_at_ms = ?
      WHERE product_id = ? AND quantity >= ?
      ''',
      [quantity, nowMs, productId, quantity],
    );
    if (updatedCount == 0) {
      throw const SaleFailure('Not enough stock available.');
    }
  }

  Future<void> _restoreStock(
    Transaction txn, {
    required int productId,
    required int quantity,
    required int nowMs,
  }) async {
    await txn.rawUpdate(
      '''
      UPDATE products
      SET quantity = quantity + ?, updated_at_ms = ?
      WHERE product_id = ?
      ''',
      [quantity, nowMs, productId],
    );
  }
}

class _ProductSnapshot {
  const _ProductSnapshot({
    required this.productId,
    required this.productName,
    required this.categoryName,
    required this.quantity,
    required this.isActive,
    this.purchasePriceMinor,
  });

  final int productId;
  final String productName;
  final String categoryName;
  final int? purchasePriceMinor;
  final int quantity;
  final bool isActive;
}

class _CustomerSnapshot {
  const _CustomerSnapshot({required this.customerId, required this.isActive});

  final int customerId;
  final bool isActive;
}

class _ArchiveSaleSnapshot {
  const _ArchiveSaleSnapshot({
    required this.saleId,
    required this.saleItemId,
    required this.productId,
    required this.status,
    required this.quantitySold,
  });

  final int saleId;
  final int saleItemId;
  final int productId;
  final String status;
  final int quantitySold;
}

const _productSnapshotQuery = '''
  SELECT
    p.product_id,
    p.name AS product_name,
    c.name AS category_name,
    p.purchase_price_minor,
    p.quantity,
    p.is_active
  FROM products p
  INNER JOIN categories c ON c.category_id = p.category_id
  WHERE p.product_id = ?
''';

const _archiveSaleSnapshotQuery = '''
  SELECT
    s.sale_id,
    s.status,
    si.sale_item_id,
    si.product_id,
    si.quantity_sold
  FROM sales s
  INNER JOIN sale_items si ON si.sale_id = s.sale_id
  WHERE s.sale_id = ?
''';
