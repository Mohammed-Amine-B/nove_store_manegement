import '../../../core/database/sqlite_database_service.dart';
import '../domain/customer.dart';
import '../domain/customer_detail.dart';
import '../domain/customer_filters.dart';
import '../domain/customer_list_item.dart';
import '../domain/customer_repository.dart';
import '../domain/customer_payment_request.dart';

class SqliteCustomerRepository implements CustomerRepository {
  const SqliteCustomerRepository({
    required SqliteDatabaseService databaseService,
  }) : _databaseService = databaseService;

  final SqliteDatabaseService _databaseService;

  @override
  Future<List<CustomerListItem>> getCustomers({
    CustomerFilters filters = const CustomerFilters(),
  }) async {
    final db = await _databaseService.open();
    final query = _CustomerQueryBuilder(filters);
    final rows = await db.rawQuery(query.sql, query.args);
    return rows.map(_customerListItemFromRow).toList();
  }

  @override
  Future<List<CustomerListItem>> searchCustomers(String query) {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) {
      return getCustomers();
    }
    return getCustomers(
      filters: CustomerFilters(
        nameQuery: trimmedQuery,
        phoneQuery: trimmedQuery,
      ),
    );
  }

  @override
  Future<Customer> getCustomerById(int customerId) async {
    final db = await _databaseService.open();
    final rows = await db.query(
      'customers',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const CustomerFailure('Customer was not found.');
    }
    return _customerFromRow(rows.first);
  }

  @override
  Future<CustomerListItem> getCustomerSummary(int customerId) async {
    final db = await _databaseService.open();
    final rows = await db.rawQuery(_customerSummaryByIdQuery, [customerId]);
    if (rows.isEmpty) {
      throw const CustomerFailure('Customer was not found.');
    }
    return _customerListItemFromRow(rows.first);
  }

  @override
  Future<CustomerDetail> getCustomerDetail(int customerId) async {
    final customer = await getCustomerById(customerId);
    final summary = await getCustomerSummary(customerId);
    final sales = await getCustomerSales(customerId);
    final payments = await getCustomerPayments(customerId);
    return CustomerDetail(
      customer: customer,
      summary: summary,
      sales: sales,
      payments: payments,
    );
  }

  @override
  Future<List<CustomerSaleHistoryItem>> getCustomerSales(int customerId) async {
    final db = await _databaseService.open();
    final rows = await db.rawQuery(_customerSalesQuery, [customerId]);
    return rows.map(_customerSaleFromRow).toList();
  }

  @override
  Future<List<CustomerPaymentHistoryItem>> getCustomerPayments(
    int customerId,
  ) async {
    final db = await _databaseService.open();
    final rows = await db.rawQuery(_customerPaymentsQuery, [customerId]);
    return rows.map(_customerPaymentFromRow).toList();
  }

  @override
Future<void> recordCustomerPayment(CustomerPaymentRequest request) async {
  final db = await _databaseService.open();

  await db.transaction((txn) async {
    final customerRows = await txn.query(
      'customers',
      where: 'customer_id = ?',
      whereArgs: [request.customerId],
      limit: 1,
    );

    if (customerRows.isEmpty) {
      throw const CustomerFailure('Customer was not found.');
    }

    final customer = _customerFromRow(customerRows.first);
    if (!customer.isActive) {
      throw const CustomerFailure(
        'Cannot record payment for inactive customer.',
      );
    }

    if (request.amount <= 0) {
      throw const CustomerFailure('Payment amount must be greater than 0.');
    }

    final summaryRows = await txn.rawQuery(_customerSummaryByIdQuery, [
      request.customerId,
    ]);

    if (summaryRows.isEmpty) {
      throw const CustomerFailure('Customer was not found.');
    }

    final outstandingDebt =
        summaryRows.first['outstanding_debt'] as int? ?? 0;

    if (request.amount > outstandingDebt) {
      throw const CustomerFailure(
        'Payment amount cannot exceed outstanding debt.',
      );
    }

    final nowMs = _nowMs();

    await txn.insert('customer_payments', {
      'customer_id': request.customerId,
      'amount_minor': request.amount,
      'paid_at_ms': request.paidAtMs,
      'note': request.normalizedNote,
      'status': 'active',
      'void_reason': null,
      'voided_at_ms': null,
      'created_at_ms': nowMs,
      'updated_at_ms': nowMs,
    });
  });
}

  @override
  Future<Customer> createCustomer(CustomerInput input) async {
    final values = _validatedValues(input);
    final db = await _databaseService.open();
    final nowMs = _nowMs();

    final id = await db.insert('customers', {
      ...values,
      'created_at_ms': nowMs,
      'updated_at_ms': nowMs,
    });
    return getCustomerById(id);
  }

  @override
  Future<Customer> updateCustomer({
    required int customerId,
    required CustomerInput input,
  }) async {
    final values = _validatedValues(input);
    final db = await _databaseService.open();
    final updatedCount = await db.update(
      'customers',
      {...values, 'updated_at_ms': _nowMs()},
      where: 'customer_id = ?',
      whereArgs: [customerId],
    );
    if (updatedCount == 0) {
      throw const CustomerFailure('Customer was not found.');
    }
    return getCustomerById(customerId);
  }

  @override
  Future<Customer> deactivateCustomer(int customerId) {
    return _setActive(customerId: customerId, isActive: false);
  }

  @override
  Future<Customer> activateCustomer(int customerId) {
    return _setActive(customerId: customerId, isActive: true);
  }

  @override
  Future<bool> canHardDeleteCustomer(int customerId) async {
    final db = await _databaseService.open();
    final rows = await db.rawQuery(
      '''
      SELECT
        (
          SELECT COUNT(*)
          FROM sales
          WHERE customer_id = ?
        ) AS sales_count,
        (
          SELECT COUNT(*)
          FROM customer_payments
          WHERE customer_id = ?
        ) AS payments_count
    ''',
      [customerId, customerId],
    );
    final row = rows.first;
    return (row['sales_count'] as int) == 0 &&
        (row['payments_count'] as int) == 0;
  }

  @override
  Future<bool> deleteCustomerIfSafe(int customerId) async {
    final db = await _databaseService.open();
    if (!await canHardDeleteCustomer(customerId)) {
      return false;
    }
    final deletedCount = await db.delete(
      'customers',
      where: 'customer_id = ?',
      whereArgs: [customerId],
    );
    return deletedCount > 0;
  }

  Future<Customer> _setActive({
    required int customerId,
    required bool isActive,
  }) async {
    final db = await _databaseService.open();
    final updatedCount = await db.update(
      'customers',
      {'is_active': isActive ? 1 : 0, 'updated_at_ms': _nowMs()},
      where: 'customer_id = ?',
      whereArgs: [customerId],
    );
    if (updatedCount == 0) {
      throw const CustomerFailure('Customer was not found.');
    }
    return getCustomerById(customerId);
  }

  Map<String, Object?> _validatedValues(CustomerInput input) {
    final name = input.trimmedName;
    if (name.isEmpty) {
      throw const CustomerFailure('Customer name is required.');
    }

    return {
      'name': name,
      'phone': input.normalizedPhone,
      'note': input.normalizedNote,
      'is_active': input.isActive ? 1 : 0,
    };
  }

  Customer _customerFromRow(Map<String, Object?> row) {
    return Customer(
      id: row['customer_id'] as int,
      name: row['name'] as String,
      phone: row['phone'] as String?,
      note: row['note'] as String?,
      isActive: (row['is_active'] as int) == 1,
      createdAtMs: row['created_at_ms'] as int,
      updatedAtMs: row['updated_at_ms'] as int,
    );
  }

  CustomerListItem _customerListItemFromRow(Map<String, Object?> row) {
    return CustomerListItem(
      customer: _customerFromRow(row),
      outstandingDebt: row['outstanding_debt'] as int? ?? 0,
      totalPaid: row['total_paid'] as int? ?? 0,
      salesCount: row['sales_count'] as int? ?? 0,
      lastSaleAtMs: row['last_sale_at_ms'] as int?,
    );
  }

  CustomerSaleHistoryItem _customerSaleFromRow(Map<String, Object?> row) {
    return CustomerSaleHistoryItem(
      saleId: row['sale_id'] as int,
      productNameSnapshot: row['product_name_snapshot'] as String,
      quantity: row['quantity_sold'] as int,
      unitPrice: row['unit_price_snapshot_minor'] as int,
      total: row['total_amount_minor'] as int,
      paidAmount: row['paid_amount_minor'] as int,
      remainingAmount: row['remaining_amount_minor'] as int,
      paymentStatus: row['payment_status'] as String,
      soldAtMs: row['sold_at_ms'] as int,
      status: row['status'] as String,
    );
  }

  CustomerPaymentHistoryItem _customerPaymentFromRow(Map<String, Object?> row) {
    return CustomerPaymentHistoryItem(
      paymentId: row['payment_id'] as int,
      amount: row['amount_minor'] as int,
      paidAtMs: row['paid_at_ms'] as int,
      note: row['note'] as String?,
      status: row['status'] as String,
      voidReason: row['void_reason'] as String?,
    );
  }

  int _nowMs() => DateTime.now().toUtc().millisecondsSinceEpoch;
}

class _CustomerQueryBuilder {
  _CustomerQueryBuilder(this.filters);

  final CustomerFilters filters;
  final List<Object?> args = [];

  String get sql {
    final where = <String>[];

    final nameQuery = filters.nameQuery?.trim();
    final phoneQuery = filters.phoneQuery?.trim();
    if (nameQuery != null &&
        nameQuery.isNotEmpty &&
        phoneQuery != null &&
        phoneQuery.isNotEmpty &&
        nameQuery == phoneQuery) {
      where.add('(name LIKE ? COLLATE NOCASE OR phone LIKE ? COLLATE NOCASE)');
      args.addAll(['%$nameQuery%', '%$phoneQuery%']);
    } else {
      if (nameQuery != null && nameQuery.isNotEmpty) {
        where.add('name LIKE ? COLLATE NOCASE');
        args.add('%$nameQuery%');
      }
      if (phoneQuery != null && phoneQuery.isNotEmpty) {
        where.add('phone LIKE ? COLLATE NOCASE');
        args.add('%$phoneQuery%');
      }
    }

    switch (filters.debtStatus) {
      case CustomerDebtStatusFilter.all:
        break;
      case CustomerDebtStatusFilter.hasDebt:
        where.add('outstanding_debt > 0');
      case CustomerDebtStatusFilter.noDebt:
        where.add('outstanding_debt <= 0');
    }

    switch (filters.activeStatus) {
      case CustomerActiveStatusFilter.all:
        break;
      case CustomerActiveStatusFilter.active:
        where.add('is_active = 1');
      case CustomerActiveStatusFilter.inactive:
        where.add('is_active = 0');
    }

    final whereClause = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    return '''
      SELECT *
      FROM ($_customerSummaryBaseQuery)
      $whereClause
      ORDER BY name COLLATE NOCASE ASC
    ''';
  }
}

const _customerSummarySelectColumns = '''
  c.customer_id,
  c.name,
  c.phone,
  c.note,
  c.is_active,
  c.created_at_ms,
  c.updated_at_ms,
  COALESCE(s.outstanding_sales, 0) - COALESCE(p.active_payments, 0)
    AS outstanding_debt,
  COALESCE(s.sales_paid, 0) + COALESCE(p.active_payments, 0)
    AS total_paid,
  COALESCE(s.sales_count, 0) AS sales_count,
  s.last_sale_at_ms AS last_sale_at_ms
''';

const _customerSummaryBaseQuery =
    '''
  SELECT $_customerSummarySelectColumns
  FROM customers c
  LEFT JOIN (
    SELECT
      customer_id,
      SUM(remaining_amount_minor) AS outstanding_sales,
      SUM(paid_amount_minor) AS sales_paid,
      COUNT(*) AS sales_count,
      MAX(sold_at_ms) AS last_sale_at_ms
    FROM sales
    WHERE customer_id IS NOT NULL AND status = 'active'
    GROUP BY customer_id
  ) s ON s.customer_id = c.customer_id
  LEFT JOIN (
    SELECT
      customer_id,
      SUM(amount_minor) AS active_payments
    FROM customer_payments
    WHERE status = 'active'
    GROUP BY customer_id
  ) p ON p.customer_id = c.customer_id
''';

const _customerSummaryByIdQuery =
    '''
  SELECT *
  FROM ($_customerSummaryBaseQuery)
  WHERE customer_id = ?
''';

const _customerSalesQuery = '''
  SELECT
    s.sale_id,
    si.product_name_snapshot,
    si.quantity_sold,
    si.unit_price_snapshot_minor,
    si.total_amount_minor,
    s.paid_amount_minor,
    s.remaining_amount_minor,
    s.payment_status,
    s.sold_at_ms,
    s.status
  FROM sales s
  INNER JOIN sale_items si ON si.sale_id = s.sale_id
  WHERE s.customer_id = ?
  ORDER BY s.sold_at_ms DESC, s.sale_id DESC
''';

const _customerPaymentsQuery = '''
  SELECT
    payment_id,
    amount_minor,
    paid_at_ms,
    note,
    status,
    void_reason
  FROM customer_payments
  WHERE customer_id = ?
  ORDER BY paid_at_ms DESC, payment_id DESC
''';
