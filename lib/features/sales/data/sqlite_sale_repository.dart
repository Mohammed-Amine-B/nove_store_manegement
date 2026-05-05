import '../../../core/database/sqlite_database_service.dart';
import '../domain/archive_filters.dart';
import '../domain/archive_sale_row.dart';
import '../domain/archive_summary.dart';
import '../domain/sale.dart';
import '../domain/sale_item.dart';
import '../domain/sale_repository.dart';
import '../domain/today_sales_summary.dart';

class SqliteSaleRepository implements SaleRepository {
  const SqliteSaleRepository({required SqliteDatabaseService databaseService})
    : _databaseService = databaseService;

  final SqliteDatabaseService _databaseService;

  @override
  Future<List<Sale>> getTodaySales({DateTime? now}) async {
    final bounds = _localDayBounds(now ?? DateTime.now());
    return getSalesByDateRange(startMs: bounds.startMs, endMs: bounds.endMs);
  }

  @override
  Future<List<Sale>> getSalesByDateRange({
    required int startMs,
    required int endMs,
  }) async {
    final db = await _databaseService.open();
    final rows = await db.rawQuery(_saleListQuery, [startMs, endMs]);
    return rows.map(_saleFromRow).toList();
  }

  @override
  Future<TodaySalesSummary> getTodaySummary({DateTime? now}) async {
    final bounds = _localDayBounds(now ?? DateTime.now());
    final db = await _databaseService.open();
    final rows = await db.rawQuery(_todaySummaryQuery, [
      bounds.startMs,
      bounds.endMs,
    ]);
    final row = rows.first;
    return TodaySalesSummary(
      totalRevenueMinor: row['total_revenue_minor'] as int? ?? 0,
      salesCount: row['sales_count'] as int? ?? 0,
      totalItemsSold: row['total_items_sold'] as int? ?? 0,
      cancelledSalesCount: row['cancelled_sales_count'] as int? ?? 0,
    );
  }

  @override
  Future<List<ArchiveSaleRow>> getSalesForDate({
    required DateTime selectedDate,
    ArchiveFilters filters = const ArchiveFilters(),
  }) async {
    final bounds = _localDayBounds(selectedDate);
    final db = await _databaseService.open();
    final query = _ArchiveQueryBuilder(
      startMs: bounds.startMs,
      endMs: bounds.endMs,
      filters: filters,
    );
    final rows = await db.rawQuery(query.sql, query.args);
    return rows.map(_archiveSaleRowFromRow).toList();
  }

  @override
  Future<ArchiveSummary> getArchiveSummaryForDate({
    required DateTime selectedDate,
  }) async {
    final bounds = _localDayBounds(selectedDate);
    final db = await _databaseService.open();
    final rows = await db.rawQuery(_archiveSummaryQuery, [
      bounds.startMs,
      bounds.endMs,
    ]);
    final row = rows.first;
    return ArchiveSummary(
      totalRevenueMinor: row['total_revenue_minor'] as int? ?? 0,
      salesCount: row['sales_count'] as int? ?? 0,
      totalItemsSold: row['total_items_sold'] as int? ?? 0,
      cancelledSalesCount: row['cancelled_sales_count'] as int? ?? 0,
    );
  }

  @override
  Future<Sale> getSaleById(int saleId) async {
    final db = await _databaseService.open();
    final rows = await db.rawQuery(_saleByIdQuery, [saleId]);
    if (rows.isEmpty) {
      throw const SaleFailure('Sale was not found.');
    }
    return _saleFromRow(rows.first);
  }
}

ArchiveSaleRow _archiveSaleRowFromRow(Map<String, Object?> row) {
  return ArchiveSaleRow(
    saleId: row['sale_id'] as int,
    productNameSnapshot: row['product_name_snapshot'] as String,
    categoryNameSnapshot: row['category_name_snapshot'] as String,
    barcode: row['product_barcode'] as String?,
    quantitySold: row['quantity_sold'] as int,
    unitPriceSnapshotMinor: row['unit_price_snapshot_minor'] as int,
    totalAmountMinor: row['item_total_amount_minor'] as int,
    soldAtMs: row['sold_at_ms'] as int,
    customerDisplayName: row['customer_display_name'] as String,
    status: _saleStatus(row['status'] as String),
  );
}

class LocalDayBounds {
  const LocalDayBounds({required this.startMs, required this.endMs});

  final int startMs;
  final int endMs;
}

LocalDayBounds _localDayBounds(DateTime value) {
  final localValue = value.toLocal();
  final start = DateTime(localValue.year, localValue.month, localValue.day);
  final end = start.add(const Duration(days: 1));
  return LocalDayBounds(
    startMs: start.toUtc().millisecondsSinceEpoch,
    endMs: end.toUtc().millisecondsSinceEpoch,
  );
}

Sale _saleFromRow(Map<String, Object?> row) {
  final saleId = row['sale_id'] as int;
  return Sale(
    id: saleId,
    customerId: row['customer_id'] as int?,
    soldAtMs: row['sold_at_ms'] as int,
    totalAmountMinor: row['total_amount_minor'] as int,
    paidAmountMinor: row['paid_amount_minor'] as int,
    remainingAmountMinor: row['remaining_amount_minor'] as int,
    paymentStatus: _paymentStatus(row['payment_status'] as String),
    status: _saleStatus(row['status'] as String),
    cancelReason: row['cancel_reason'] as String?,
    cancelledAtMs: row['cancelled_at_ms'] as int?,
    createdAtMs: row['created_at_ms'] as int,
    updatedAtMs: row['updated_at_ms'] as int,
    item: SaleItem(
      id: row['sale_item_id'] as int,
      saleId: saleId,
      productId: row['product_id'] as int,
      productNameSnapshot: row['product_name_snapshot'] as String,
      categoryNameSnapshot: row['category_name_snapshot'] as String,
      quantitySold: row['quantity_sold'] as int,
      unitPriceSnapshotMinor: row['unit_price_snapshot_minor'] as int,
      purchasePriceSnapshotMinor: row['purchase_price_snapshot_minor'] as int?,
      totalAmountMinor: row['item_total_amount_minor'] as int,
      productBarcode: row['product_barcode'] as String?,
    ),
  );
}

SalePaymentStatus _paymentStatus(String value) {
  return switch (value) {
    'paid' => SalePaymentStatus.paid,
    'partial' => SalePaymentStatus.partial,
    'unpaid' => SalePaymentStatus.unpaid,
    _ => throw SaleFailure('Unknown sale payment status: $value'),
  };
}

SaleStatus _saleStatus(String value) {
  return switch (value) {
    'active' => SaleStatus.active,
    'cancelled' => SaleStatus.cancelled,
    _ => throw SaleFailure('Unknown sale status: $value'),
  };
}

const _saleSelectColumns = '''
  s.sale_id,
  s.customer_id,
  s.sold_at_ms,
  s.total_amount_minor,
  s.paid_amount_minor,
  s.remaining_amount_minor,
  s.payment_status,
  s.status,
  s.cancel_reason,
  s.cancelled_at_ms,
  s.created_at_ms,
  s.updated_at_ms,
  si.sale_item_id,
  si.product_id,
  si.product_name_snapshot,
  si.category_name_snapshot,
  si.quantity_sold,
  si.unit_price_snapshot_minor,
  si.purchase_price_snapshot_minor,
  si.total_amount_minor AS item_total_amount_minor,
  p.barcode AS product_barcode
''';

const _saleListQuery =
    '''
  SELECT $_saleSelectColumns
  FROM sales s
  INNER JOIN sale_items si ON si.sale_id = s.sale_id
  LEFT JOIN products p ON p.product_id = si.product_id
  WHERE s.sold_at_ms >= ? AND s.sold_at_ms < ?
  ORDER BY s.sold_at_ms DESC, s.sale_id DESC
''';

const _saleByIdQuery =
    '''
  SELECT $_saleSelectColumns
  FROM sales s
  INNER JOIN sale_items si ON si.sale_id = s.sale_id
  LEFT JOIN products p ON p.product_id = si.product_id
  WHERE s.sale_id = ?
''';

const _todaySummaryQuery = '''
  SELECT
    COALESCE(SUM(CASE WHEN s.status = 'active' THEN s.total_amount_minor ELSE 0 END), 0)
      AS total_revenue_minor,
    COALESCE(SUM(CASE WHEN s.status = 'active' THEN 1 ELSE 0 END), 0)
      AS sales_count,
    COALESCE(SUM(CASE WHEN s.status = 'active' THEN si.quantity_sold ELSE 0 END), 0)
      AS total_items_sold,
    COALESCE(SUM(CASE WHEN s.status = 'cancelled' THEN 1 ELSE 0 END), 0)
      AS cancelled_sales_count
  FROM sales s
  INNER JOIN sale_items si ON si.sale_id = s.sale_id
  WHERE s.sold_at_ms >= ? AND s.sold_at_ms < ?
''';

const _archiveSelectColumns = '''
  s.sale_id,
  s.sold_at_ms,
  s.status,
  si.product_name_snapshot,
  si.category_name_snapshot,
  si.quantity_sold,
  si.unit_price_snapshot_minor,
  si.total_amount_minor AS item_total_amount_minor,
  p.barcode AS product_barcode,
  COALESCE(cu.name, 'Walk-in') AS customer_display_name
''';

class _ArchiveQueryBuilder {
  _ArchiveQueryBuilder({
    required this.startMs,
    required this.endMs,
    required this.filters,
  });

  final int startMs;
  final int endMs;
  final ArchiveFilters filters;
  final List<Object?> args = [];

  String get sql {
    final where = <String>['s.sold_at_ms >= ?', 's.sold_at_ms < ?'];
    args.addAll([startMs, endMs]);

    switch (filters.status) {
      case ArchiveSaleStatusFilter.all:
        break;
      case ArchiveSaleStatusFilter.active:
        where.add("s.status = 'active'");
      case ArchiveSaleStatusFilter.cancelled:
        where.add("s.status = 'cancelled'");
    }

    final query = filters.query.trim();
    if (query.isNotEmpty) {
      final saleId = _saleIdFromQuery(query);
      where.add('''
        (
          si.product_name_snapshot LIKE ? COLLATE NOCASE OR
          p.barcode LIKE ? COLLATE NOCASE OR
          COALESCE(cu.name, 'Walk-in') LIKE ? COLLATE NOCASE OR
          CAST(s.sale_id AS TEXT) LIKE ?
          ${saleId == null ? '' : 'OR s.sale_id = ?'}
        )
      ''');
      args.addAll(['%$query%', '%$query%', '%$query%', '%$query%']);
      if (saleId != null) {
        args.add(saleId);
      }
    }

    return '''
      SELECT $_archiveSelectColumns
      FROM sales s
      INNER JOIN sale_items si ON si.sale_id = s.sale_id
      LEFT JOIN products p ON p.product_id = si.product_id
      LEFT JOIN customers cu ON cu.customer_id = s.customer_id
      WHERE ${where.join(' AND ')}
      ORDER BY s.sold_at_ms DESC, s.sale_id DESC
    ''';
  }

  int? _saleIdFromQuery(String query) {
    final normalized = query
        .toLowerCase()
        .replaceFirst(RegExp(r'^s-?'), '')
        .trim();
    return int.tryParse(normalized);
  }
}

const _archiveSummaryQuery = '''
  SELECT
    COALESCE(SUM(CASE WHEN s.status = 'active' THEN s.total_amount_minor ELSE 0 END), 0)
      AS total_revenue_minor,
    COALESCE(SUM(CASE WHEN s.status = 'active' THEN 1 ELSE 0 END), 0)
      AS sales_count,
    COALESCE(SUM(CASE WHEN s.status = 'active' THEN si.quantity_sold ELSE 0 END), 0)
      AS total_items_sold,
    COALESCE(SUM(CASE WHEN s.status = 'cancelled' THEN 1 ELSE 0 END), 0)
      AS cancelled_sales_count
  FROM sales s
  INNER JOIN sale_items si ON si.sale_id = s.sale_id
  WHERE s.sold_at_ms >= ? AND s.sold_at_ms < ?
''';
