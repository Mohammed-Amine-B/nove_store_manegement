import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/features/products/domain/product.dart';
import 'package:nove_store_manegement/features/products/domain/product_filters.dart';
import 'package:nove_store_manegement/features/products/domain/product_repository.dart';
import 'package:nove_store_manegement/features/sales/domain/archive_filters.dart';
import 'package:nove_store_manegement/features/sales/domain/archive_sale_row.dart';
import 'package:nove_store_manegement/features/sales/domain/archive_sale_requests.dart';
import 'package:nove_store_manegement/features/sales/domain/archive_summary.dart';
import 'package:nove_store_manegement/features/sales/domain/create_customer_sale_request.dart';
import 'package:nove_store_manegement/features/sales/domain/create_sale_request.dart';
import 'package:nove_store_manegement/features/sales/domain/sale.dart';
import 'package:nove_store_manegement/features/sales/domain/sale_item.dart';
import 'package:nove_store_manegement/features/sales/domain/sale_repository.dart';
import 'package:nove_store_manegement/features/sales/domain/sale_transaction_service.dart';
import 'package:nove_store_manegement/features/sales/domain/today_sales_summary.dart';
import 'package:nove_store_manegement/features/sales/presentation/cubit/archive_cubit.dart';
import 'package:nove_store_manegement/features/sales/presentation/sales_archive_page.dart';

void main() {
  testWidgets('archive page loads real rows and summary', (tester) async {
    final repository = _FakeSaleRepository(_archiveRows());
    await _pumpPage(tester, repository);

    expect(find.text('Sales Archive: May 4, 2026'), findsOneWidget);
    expect(find.text('READ-ONLY MODE'), findsOneWidget);
    expect(find.text('Unlock Edit Mode'), findsOneWidget);
    expect(find.text('Coca Cola 1L'), findsOneWidget);
    expect(find.text('Bread'), findsOneWidget);
    expect(find.text('240 DA'), findsAtLeastNWidgets(1));
    expect(find.text('315 DA'), findsOneWidget);
    expect(find.text('3 records'), findsAtLeastNWidgets(1));
  });

  testWidgets('date picker loads selected archive date', (tester) async {
    final repository = _FakeSaleRepository(_archiveRows());
    await _pumpPage(tester, repository);

    await tester.tap(find.text('May 4, 2026').first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('5').last);
    await tester.tap(find.text('OK'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.lastSelectedDate, DateTime(2026, 5, 5));
    expect(find.text('Sales Archive: May 5, 2026'), findsOneWidget);
    expect(find.text('Milk Pack'), findsOneWidget);
    expect(find.text('Coca Cola 1L'), findsNothing);
  });

  testWidgets('today button loads current local day', (tester) async {
    final repository = _FakeSaleRepository(_archiveRows());
    await _pumpPage(tester, repository, selectedDate: DateTime(2026, 5, 5));

    await tester.tap(find.text('Today'));
    await tester.pump(const Duration(milliseconds: 300));

    final now = DateTime.now();
    expect(repository.lastSelectedDate, DateTime(now.year, now.month, now.day));
  });

  testWidgets('quick search and status filter update archive rows', (
    tester,
  ) async {
    final repository = _FakeSaleRepository(_archiveRows());
    await _pumpPage(tester, repository);

    await tester.enterText(
      find.widgetWithText(TextField, 'Quick search archived sales...'),
      'cola',
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.lastFilters.query, 'cola');
    expect(find.text('Coca Cola 1L'), findsOneWidget);
    expect(find.text('Bread'), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextField, 'Quick search archived sales...'),
      '',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('All statuses'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Cancelled').last);
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.lastFilters.status, ArchiveSaleStatusFilter.cancelled);
    expect(find.text('Chocolate Bar'), findsOneWidget);
    expect(find.text('CANCELLED'), findsOneWidget);
    expect(find.text('Coca Cola 1L'), findsNothing);
  });

  testWidgets('PIN dialog shows error for wrong mock PIN', (tester) async {
    final repository = _FakeSaleRepository(_archiveRows());
    await _pumpPage(tester, repository);

    await tester.tap(find.text('Unlock Edit Mode'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Enter PIN'), findsAtLeastNWidgets(1));
    expect(
      find.text('Historical data modification requires security clearance.'),
      findsOneWidget,
    );
    expect(
      find.text('Temporary mock PIN for this phase: 1234'),
      findsOneWidget,
    );

    await tester.enterText(find.widgetWithText(TextField, 'Enter PIN'), '0000');
    await tester.tap(find.text('Unlock').last);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Wrong PIN. Please try again.'), findsOneWidget);
    expect(find.text('READ-ONLY MODE'), findsOneWidget);
  });

  testWidgets('correct mock PIN unlocks edit mode and enables buttons', (
    tester,
  ) async {
    final repository = _FakeSaleRepository(_archiveRows());
    await _pumpPage(tester, repository);

    await tester.tap(find.text('Unlock Edit Mode'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.widgetWithText(TextField, 'Enter PIN'), '1234');
    await tester.tap(find.text('Unlock').last);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('EDIT MODE UNLOCKED'), findsOneWidget);
    expect(find.text('Exit Edit Mode'), findsOneWidget);

    await tester.tap(find.text('Add Sale to This Date'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Add Sale to Selected Date'), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Edit Archived Sale'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byTooltip('Cancel archived sale').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Cancel Archived Sale'), findsOneWidget);
  });

  testWidgets('add archived sale calls transaction service and refreshes', (
    tester,
  ) async {
    final repository = _FakeSaleRepository(_archiveRows());
    final productRepository = _FakeProductRepository([
      _product(id: 7, name: 'Detergent', categoryName: 'Cleaning'),
    ]);
    final transactionService = _FakeSaleTransactionService();
    await _pumpPage(
      tester,
      repository,
      productRepository: productRepository,
      transactionService: transactionService,
    );

    final initialLoadCount = repository.loadCount;
    await tester.tap(find.text('Unlock Edit Mode'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.widgetWithText(TextField, 'Enter PIN'), '1234');
    await tester.tap(find.text('Unlock').last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Add Sale to This Date'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Save Sale to Archive Date'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(transactionService.addRequests.single.productId, 7);
    expect(transactionService.addRequests.single.quantity, 1);
    expect(transactionService.addRequests.single.unitPriceMinor, 450);
    expect(repository.loadCount, greaterThan(initialLoadCount));
  });
}

Future<void> _pumpPage(
  WidgetTester tester,
  _FakeSaleRepository repository, {
  DateTime? selectedDate,
  ProductRepository? productRepository,
  SaleTransactionService? transactionService,
}) async {
  tester.view.physicalSize = const Size(1800, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final cubit = ArchiveCubit(repository: repository);
  addTearDown(cubit.close);
  await cubit.loadArchive(selectedDate: selectedDate ?? DateTime(2026, 5, 4));

  await tester.pumpWidget(
    MaterialApp(
      home: BlocProvider.value(
        value: cubit,
        child: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: SalesArchivePage(
              productRepository: productRepository,
              transactionService: transactionService,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

List<_ArchiveRecord> _archiveRows() {
  return [
    _ArchiveRecord(
      date: DateTime(2026, 5, 4),
      row: _row(
        saleId: 901,
        product: 'Coca Cola 1L',
        category: 'Drinks',
        barcode: '6130012345678',
        quantity: 2,
        unitPrice: 120,
        customer: 'Walk-in',
        soldAt: DateTime(2026, 5, 4, 9, 14),
      ),
    ),
    _ArchiveRecord(
      date: DateTime(2026, 5, 4),
      row: _row(
        saleId: 902,
        product: 'Bread',
        category: 'Bakery',
        barcode: null,
        quantity: 5,
        unitPrice: 15,
        customer: 'Walk-in',
        soldAt: DateTime(2026, 5, 4, 9, 35),
      ),
    ),
    _ArchiveRecord(
      date: DateTime(2026, 5, 4),
      row: _row(
        saleId: 903,
        product: 'Chocolate Bar',
        category: 'Snacks',
        barcode: null,
        quantity: 4,
        unitPrice: 60,
        customer: 'Walk-in',
        soldAt: DateTime(2026, 5, 4, 11, 18),
        status: SaleStatus.cancelled,
      ),
    ),
    _ArchiveRecord(
      date: DateTime(2026, 5, 5),
      row: _row(
        saleId: 904,
        product: 'Milk Pack',
        category: 'Dairy',
        barcode: '6130098765432',
        quantity: 3,
        unitPrice: 95,
        customer: 'Ahmed Benali',
        soldAt: DateTime(2026, 5, 5, 10, 2),
      ),
    ),
  ];
}

ArchiveSaleRow _row({
  required int saleId,
  required String product,
  required String category,
  required String? barcode,
  required int quantity,
  required int unitPrice,
  required String customer,
  required DateTime soldAt,
  SaleStatus status = SaleStatus.active,
}) {
  return ArchiveSaleRow(
    saleId: saleId,
    productNameSnapshot: product,
    categoryNameSnapshot: category,
    barcode: barcode,
    quantitySold: quantity,
    unitPriceSnapshotMinor: unitPrice,
    totalAmountMinor: quantity * unitPrice,
    soldAtMs: soldAt.toUtc().millisecondsSinceEpoch,
    customerDisplayName: customer,
    status: status,
  );
}

class _ArchiveRecord {
  const _ArchiveRecord({required this.date, required this.row});

  final DateTime date;
  final ArchiveSaleRow row;
}

class _FakeSaleRepository implements SaleRepository {
  _FakeSaleRepository(this.records);

  final List<_ArchiveRecord> records;
  DateTime? lastSelectedDate;
  ArchiveFilters lastFilters = const ArchiveFilters();
  int loadCount = 0;

  @override
  Future<List<ArchiveSaleRow>> getSalesForDate({
    required DateTime selectedDate,
    ArchiveFilters filters = const ArchiveFilters(),
  }) async {
    loadCount++;
    lastSelectedDate = _localDate(selectedDate);
    lastFilters = filters;
    return _filteredRows(selectedDate, filters);
  }

  @override
  Future<ArchiveSummary> getArchiveSummaryForDate({
    required DateTime selectedDate,
  }) async {
    final rows = _rowsForDate(selectedDate);
    final activeRows = rows.where((row) => row.status == SaleStatus.active);
    return ArchiveSummary(
      totalRevenueMinor: activeRows.fold(
        0,
        (total, row) => total + row.totalAmountMinor,
      ),
      salesCount: activeRows.length,
      totalItemsSold: activeRows.fold(
        0,
        (total, row) => total + row.quantitySold,
      ),
      cancelledSalesCount: rows
          .where((row) => row.status == SaleStatus.cancelled)
          .length,
    );
  }

  List<ArchiveSaleRow> _filteredRows(
    DateTime selectedDate,
    ArchiveFilters filters,
  ) {
    var rows = _rowsForDate(selectedDate);
    rows = switch (filters.status) {
      ArchiveSaleStatusFilter.all => rows,
      ArchiveSaleStatusFilter.active =>
        rows.where((row) => row.status == SaleStatus.active).toList(),
      ArchiveSaleStatusFilter.cancelled =>
        rows.where((row) => row.status == SaleStatus.cancelled).toList(),
    };

    final query = filters.query.trim().toLowerCase();
    if (query.isEmpty) {
      return rows;
    }
    return rows.where((row) {
      return row.productNameSnapshot.toLowerCase().contains(query) ||
          (row.barcode ?? '').toLowerCase().contains(query) ||
          row.customerDisplayName.toLowerCase().contains(query) ||
          '${row.saleId}'.contains(query) ||
          's-${row.saleId}'.contains(query);
    }).toList();
  }

  List<ArchiveSaleRow> _rowsForDate(DateTime selectedDate) {
    final date = _localDate(selectedDate);
    return records
        .where((record) => record.date == date)
        .map((record) => record.row)
        .toList();
  }

  @override
  Future<Sale> getSaleById(int saleId) async {
    return _sale(id: saleId);
  }

  @override
  Future<List<Sale>> getSalesByDateRange({
    required int startMs,
    required int endMs,
  }) async {
    return const [];
  }

  @override
  Future<List<Sale>> getTodaySales({DateTime? now}) async {
    return const [];
  }

  @override
  Future<TodaySalesSummary> getTodaySummary({DateTime? now}) async {
    return const TodaySalesSummary(
      totalRevenueMinor: 0,
      salesCount: 0,
      totalItemsSold: 0,
      cancelledSalesCount: 0,
    );
  }
}

class _FakeProductRepository implements ProductRepository {
  const _FakeProductRepository(this.products);

  final List<Product> products;

  @override
  Future<List<Product>> getProducts({
    ProductFilters filters = const ProductFilters(),
  }) async {
    return products;
  }

  @override
  Future<List<Product>> searchProducts(String query) async {
    return products;
  }

  @override
  Future<Product> getProductById(int productId) async {
    return products.firstWhere((product) => product.id == productId);
  }

  @override
  Future<Product> getProductDetailsData(int productId) {
    return getProductById(productId);
  }

  @override
  Future<Product> createProduct(ProductInput input) {
    throw UnimplementedError();
  }

  @override
  Future<Product> updateProduct({
    required int productId,
    required ProductInput input,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<bool> canHardDeleteProduct(int productId) async {
    return false;
  }

  @override
  Future<bool> deleteProductIfSafe(int productId) async {
    return false;
  }

  @override
  Future<Product> deactivateProduct(int productId) {
    throw UnimplementedError();
  }
}

class _FakeSaleTransactionService implements SaleTransactionService {
  final addRequests = <AddArchiveSaleRequest>[];

  @override
  Future<Sale> createNormalSale(CreateSaleRequest request) async {
    return _sale(id: 1);
  }

  @override
  Future<Sale> createCustomerSale(CreateCustomerSaleRequest request) async {
    return _sale(id: 2);
  }

  @override
  Future<Sale> addSaleToArchiveDate(AddArchiveSaleRequest request) async {
    addRequests.add(request);
    return _sale(id: 99);
  }

  @override
  Future<Sale> editArchivedSale(EditArchivedSaleRequest request) async {
    return _sale(id: request.saleId);
  }

  @override
  Future<Sale> cancelArchivedSale(CancelArchivedSaleRequest request) async {
    return _sale(id: request.saleId);
  }
}

Product _product({
  required int id,
  required String name,
  required String categoryName,
}) {
  return Product(
    id: id,
    name: name,
    categoryId: 1,
    categoryName: categoryName,
    sellingPriceMinor: 450,
    quantity: 8,
    isActive: true,
    createdAtMs: 1,
    updatedAtMs: 1,
    stockStatus: ProductStockStatus.inStock,
  );
}

DateTime _localDate(DateTime value) {
  final local = value.toLocal();
  return DateTime(local.year, local.month, local.day);
}

Sale _sale({required int id}) {
  return Sale(
    id: id,
    soldAtMs: 1,
    totalAmountMinor: 120,
    paidAmountMinor: 120,
    remainingAmountMinor: 0,
    paymentStatus: SalePaymentStatus.paid,
    status: SaleStatus.active,
    createdAtMs: 1,
    updatedAtMs: 1,
    item: SaleItem(
      id: id,
      saleId: id,
      productId: 1,
      productNameSnapshot: 'Coca Cola 1L',
      categoryNameSnapshot: 'Drinks',
      quantitySold: 1,
      unitPriceSnapshotMinor: 120,
      totalAmountMinor: 120,
    ),
  );
}
