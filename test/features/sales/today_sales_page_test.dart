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
import 'package:nove_store_manegement/features/sales/presentation/cubit/sale_cubit.dart';
import 'package:nove_store_manegement/features/sales/presentation/today_sales_page.dart';

void main() {
  testWidgets('Today Sales page loads real sales', (tester) async {
    final sale = _sale(id: 1, productName: 'Milk Pack', total: 9500);
    await _pumpPage(tester, sales: [sale]);

    expect(find.text('S-1'), findsOneWidget);
    expect(find.text('Milk Pack'), findsOneWidget);
    expect(find.text('9,500 DA'), findsAtLeastNWidgets(2));
  });

  testWidgets('Sell dialog validates missing product', (tester) async {
    await _pumpPage(tester);

    await tester.tap(find.text('Sell Product'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Sale'));
    await tester.pumpAndSettle();

    expect(find.text('Product is required.'), findsOneWidget);
  });

  testWidgets('Sell dialog validates quantity and unit price', (tester) async {
    final product = _product(id: 1, name: 'Bread', quantity: 4);
    await _pumpPage(tester, products: [product]);

    await _selectProductInDialog(tester, 'Bread (4 available)');
    await tester.enterText(find.widgetWithText(TextField, '1').first, '0');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Sale'));
    await tester.pumpAndSettle();

    expect(find.text('Quantity must be greater than 0.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, '0').first, '1');
    await tester.enterText(find.widgetWithText(TextField, '1500').first, '-1');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Sale'));
    await tester.pumpAndSettle();

    expect(find.text('Unit price must be 0 or greater.'), findsOneWidget);
  });

  testWidgets('Successful sale appears in table and updates summary', (
    tester,
  ) async {
    final product = _product(
      id: 1,
      name: 'Bread',
      quantity: 4,
      sellingPriceMinor: 200,
    );
    final harness = await _pumpPage(tester, products: [product]);

    await _selectProductInDialog(tester, 'Bread (4 available)');
    await tester.enterText(find.widgetWithText(TextField, '1').first, '2');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Sale'));
    await tester.pumpAndSettle();

    expect(find.text('S-1'), findsOneWidget);
    expect(find.text('Bread'), findsWidgets);
    expect(find.text('200 DA'), findsAtLeastNWidgets(1));
    expect(find.text('400 DA'), findsAtLeastNWidgets(2));
    expect(find.text('20,000 DA'), findsNothing);
    expect(harness.productRepository.stockFor(1), 2);
  });

  testWidgets('Sell dialog shows not enough stock error', (tester) async {
    final product = _product(id: 1, name: 'Bread', quantity: 1);
    final harness = await _pumpPage(tester, products: [product]);

    await _selectProductInDialog(tester, 'Bread (1 available)');
    await tester.enterText(find.widgetWithText(TextField, '1').first, '2');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Sale'));
    await tester.pumpAndSettle();

    expect(
      find.text('Quantity cannot exceed available stock.'),
      findsOneWidget,
    );
    expect(harness.productRepository.stockFor(1), 1);
    expect(find.text('Sell New Product'), findsOneWidget);
  });

  testWidgets('failed transaction keeps dialog open and stock unchanged', (
    tester,
  ) async {
    final product = _product(id: 1, name: 'Bread', quantity: 1);
    final harness = await _pumpPage(tester, products: [product]);

    await _selectProductInDialog(tester, 'Bread (1 available)');
    harness.productRepository.setStock(1, 0);
    await tester.tap(find.text('Confirm Sale'));
    await tester.pumpAndSettle();

    expect(find.text('Not enough stock available.'), findsAtLeastNWidgets(1));
    expect(find.text('Sell New Product'), findsOneWidget);
    expect(harness.productRepository.stockFor(1), 0);
  });

  testWidgets('search and status filter narrow the table', (tester) async {
    await _pumpPage(
      tester,
      sales: [
        _sale(id: 1, productName: 'Milk Pack', total: 9500),
        _sale(
          id: 2,
          productName: 'Bread',
          total: 1500,
          status: SaleStatus.cancelled,
        ),
      ],
    );

    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Search by product name, barcode, or sale ID...',
      ),
      'milk',
    );
    await tester.pumpAndSettle();

    expect(find.text('Milk Pack'), findsOneWidget);
    expect(find.text('Bread'), findsNothing);

    await tester.tap(find.text('Reset Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelled').last);
    await tester.pumpAndSettle();

    expect(find.text('Bread'), findsOneWidget);
    expect(find.text('Milk Pack'), findsNothing);
  });

  testWidgets('cancel and details actions remain clear mock messages', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      sales: [_sale(id: 1, productName: 'Bread', total: 1500)],
    );

    await tester.tap(find.byTooltip('Details'));
    await tester.pumpAndSettle();
    expect(
      find.text('Sale details will be implemented later.'),
      findsOneWidget,
    );

    ScaffoldMessenger.of(
      tester.element(find.byType(TodaySalesPage)),
    ).clearSnackBars();
    await tester.tap(find.byTooltip('Cancel sale'));
    await tester.pumpAndSettle();
    expect(
      find.text('Cancel sale will be implemented in the archive/cancel phase.'),
      findsOneWidget,
    );
  });
}

Future<_TodaySalesHarness> _pumpPage(
  WidgetTester tester, {
  List<Sale> sales = const [],
  List<Product> products = const [],
}) async {
  tester.view.physicalSize = const Size(1800, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final saleRepository = _FakeSaleRepository(sales);
  final productRepository = _FakeProductRepository(products);
  final transactionService = _FakeSaleTransactionService(
    saleRepository,
    productRepository,
  );
  final cubit = SaleCubit(
    repository: saleRepository,
    transactionService: transactionService,
  )..loadTodaySales();
  addTearDown(cubit.close);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: BlocProvider.value(
          value: cubit,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: TodaySalesPage(productRepository: productRepository),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _TodaySalesHarness(productRepository: productRepository);
}

Product _product({
  required int id,
  required String name,
  required int quantity,
  bool isActive = true,
  int sellingPriceMinor = 1500,
}) {
  return Product(
    id: id,
    name: name,
    categoryId: 1,
    categoryName: 'Bakery',
    barcode: '2100000000042',
    sellingPriceMinor: sellingPriceMinor,
    quantity: quantity,
    isActive: isActive,
    createdAtMs: 1,
    updatedAtMs: 1,
    stockStatus: ProductStockStatus.inStock,
  );
}

Sale _sale({
  required int id,
  required String productName,
  required int total,
  SaleStatus status = SaleStatus.active,
  int quantity = 1,
  int? unitPrice,
}) {
  return Sale(
    id: id,
    soldAtMs: DateTime(2026, 5, 4, 10).toUtc().millisecondsSinceEpoch,
    totalAmountMinor: total,
    paidAmountMinor: total,
    remainingAmountMinor: 0,
    paymentStatus: SalePaymentStatus.paid,
    status: status,
    createdAtMs: 1,
    updatedAtMs: 1,
    item: SaleItem(
      id: id,
      saleId: id,
      productId: 1,
      productNameSnapshot: productName,
      categoryNameSnapshot: 'Bakery',
      quantitySold: quantity,
      unitPriceSnapshotMinor: unitPrice ?? total,
      totalAmountMinor: total,
      productBarcode: '2100000000042',
    ),
  );
}

class _FakeSaleRepository implements SaleRepository {
  _FakeSaleRepository(List<Sale> sales) : sales = List.of(sales);

  final List<Sale> sales;

  @override
  Future<Sale> getSaleById(int saleId) async {
    return sales.firstWhere((sale) => sale.id == saleId);
  }

  @override
  Future<List<Sale>> getSalesByDateRange({
    required int startMs,
    required int endMs,
  }) async {
    return sales;
  }

  @override
  Future<List<Sale>> getTodaySales({DateTime? now}) async {
    return sales;
  }

  @override
  Future<TodaySalesSummary> getTodaySummary({DateTime? now}) async {
    return TodaySalesSummary(
      totalRevenueMinor: sales.fold(
        0,
        (total, sale) => total + sale.totalAmountMinor,
      ),
      salesCount: sales.length,
      totalItemsSold: sales.fold(
        0,
        (total, sale) => total + sale.item.quantitySold,
      ),
      cancelledSalesCount: 0,
    );
  }

  @override
  Future<List<ArchiveSaleRow>> getSalesForDate({
    required DateTime selectedDate,
    ArchiveFilters filters = const ArchiveFilters(),
  }) async {
    return const [];
  }

  @override
  Future<ArchiveSummary> getArchiveSummaryForDate({
    required DateTime selectedDate,
  }) async {
    return const ArchiveSummary(
      totalRevenueMinor: 0,
      salesCount: 0,
      totalItemsSold: 0,
      cancelledSalesCount: 0,
    );
  }
}

class _FakeSaleTransactionService implements SaleTransactionService {
  const _FakeSaleTransactionService(this.repository, this.productRepository);

  final _FakeSaleRepository repository;
  final _FakeProductRepository productRepository;

  @override
  Future<Sale> createNormalSale(CreateSaleRequest request) async {
    final product = productRepository.productById(request.productId);
    if (product == null) {
      throw const SaleFailure('Product was not found.');
    }
    if (!product.isActive) {
      throw const SaleFailure('Product is inactive.');
    }
    if (request.quantity > product.quantity) {
      throw const SaleFailure('Not enough stock available.');
    }
    productRepository.decreaseStock(request.productId, request.quantity);
    final sale = _sale(
      id: repository.sales.length + 1,
      productName: product.name,
      total: request.quantity * request.unitPriceMinor,
      quantity: request.quantity,
      unitPrice: request.unitPriceMinor,
    );
    repository.sales.add(sale);
    return sale;
  }

  @override
  Future<Sale> createCustomerSale(CreateCustomerSaleRequest request) async {
    return _sale(
      id: repository.sales.length + 1,
      productName: 'Customer Sale',
      total: 0,
    );
  }

  @override
  Future<Sale> addSaleToArchiveDate(AddArchiveSaleRequest request) async {
    return _sale(
      id: repository.sales.length + 1,
      productName: 'Archive',
      total: 0,
    );
  }

  @override
  Future<Sale> editArchivedSale(EditArchivedSaleRequest request) async {
    return repository.sales.firstWhere((sale) => sale.id == request.saleId);
  }

  @override
  Future<Sale> cancelArchivedSale(CancelArchivedSaleRequest request) async {
    return repository.sales.firstWhere((sale) => sale.id == request.saleId);
  }
}

class _FakeProductRepository implements ProductRepository {
  _FakeProductRepository(List<Product> products) : products = List.of(products);

  final List<Product> products;

  Product? productById(int productId) {
    for (final product in products) {
      if (product.id == productId) {
        return product;
      }
    }
    return null;
  }

  int? stockFor(int productId) => productById(productId)?.quantity;

  void setStock(int productId, int quantity) {
    _replaceProduct(productId, quantity: quantity);
  }

  void decreaseStock(int productId, int quantity) {
    final product = productById(productId);
    if (product == null) {
      return;
    }
    _replaceProduct(productId, quantity: product.quantity - quantity);
  }

  void _replaceProduct(int productId, {required int quantity}) {
    final index = products.indexWhere((product) => product.id == productId);
    final product = products[index];
    products[index] = Product(
      id: product.id,
      name: product.name,
      categoryId: product.categoryId,
      categoryName: product.categoryName,
      barcode: product.barcode,
      purchasePriceMinor: product.purchasePriceMinor,
      sellingPriceMinor: product.sellingPriceMinor,
      quantity: quantity,
      imagePath: product.imagePath,
      isActive: product.isActive,
      createdAtMs: product.createdAtMs,
      updatedAtMs: product.updatedAtMs,
      stockStatus: quantity == 0
          ? ProductStockStatus.outOfStock
          : ProductStockStatus.inStock,
    );
  }

  @override
  Future<bool> canHardDeleteProduct(int productId) async => true;

  @override
  Future<Product> createProduct(ProductInput input) {
    throw UnimplementedError();
  }

  @override
  Future<Product> deactivateProduct(int productId) {
    throw UnimplementedError();
  }

  @override
  Future<bool> deleteProductIfSafe(int productId) {
    throw UnimplementedError();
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
  Future<List<Product>> getProducts({
    ProductFilters filters = const ProductFilters(),
  }) async {
    return products.where((product) {
      return switch (filters.activeStatus) {
        ProductActiveStatusFilter.active => product.isActive,
        ProductActiveStatusFilter.inactive => !product.isActive,
        ProductActiveStatusFilter.all => true,
      };
    }).toList();
  }

  @override
  Future<List<Product>> searchProducts(String query) async {
    return products;
  }

  @override
  Future<Product> updateProduct({
    required int productId,
    required ProductInput input,
  }) {
    throw UnimplementedError();
  }
}

class _TodaySalesHarness {
  const _TodaySalesHarness({required this.productRepository});

  final _FakeProductRepository productRepository;
}

Future<void> _selectProductInDialog(
  WidgetTester tester,
  String productLabel,
) async {
  await tester.tap(find.text('Sell Product'));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(DropdownButtonFormField<int>));
  await tester.pumpAndSettle();
  await tester.tap(find.text(productLabel).last);
  await tester.pumpAndSettle();
}
