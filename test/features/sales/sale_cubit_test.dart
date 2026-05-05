import 'package:flutter_test/flutter_test.dart';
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
import 'package:nove_store_manegement/features/sales/presentation/cubit/sale_state.dart';

void main() {
  test('loads today sales', () async {
    final repository = _FakeSaleRepository([_sale(id: 1)]);
    final cubit = SaleCubit(
      repository: repository,
      transactionService: _FakeSaleTransactionService(),
    );
    addTearDown(cubit.close);

    await cubit.loadTodaySales();

    final state = cubit.state;
    expect(state, isA<SaleLoaded>());
    expect((state as SaleLoaded).sales.single.id, 1);
    expect(state.summary.salesCount, 1);
  });

  test('keeps previous data when sale creation fails', () async {
    final repository = _FakeSaleRepository([_sale(id: 1)]);
    final cubit = SaleCubit(
      repository: repository,
      transactionService: _FakeSaleTransactionService(
        failure: const SaleFailure('Not enough stock available.'),
      ),
    );
    addTearDown(cubit.close);

    await cubit.loadTodaySales();
    await cubit.createNormalSale(
      const CreateSaleRequest(productId: 1, quantity: 99, unitPriceMinor: 100),
    );

    final state = cubit.state;
    expect(state, isA<SaleError>());
    expect((state as SaleError).message, 'Not enough stock available.');
    expect(state.sales.single.id, 1);
  });
}

Sale _sale({required int id}) {
  return Sale(
    id: id,
    soldAtMs: 1,
    totalAmountMinor: 100,
    paidAmountMinor: 100,
    remainingAmountMinor: 0,
    paymentStatus: SalePaymentStatus.paid,
    status: SaleStatus.active,
    createdAtMs: 1,
    updatedAtMs: 1,
    item: SaleItem(
      id: id,
      saleId: id,
      productId: 1,
      productNameSnapshot: 'Bread',
      categoryNameSnapshot: 'Bakery',
      quantitySold: 1,
      unitPriceSnapshotMinor: 100,
      totalAmountMinor: 100,
    ),
  );
}

class _FakeSaleRepository implements SaleRepository {
  const _FakeSaleRepository(this.sales);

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
  const _FakeSaleTransactionService({this.failure});

  final SaleFailure? failure;

  @override
  Future<Sale> createNormalSale(CreateSaleRequest request) async {
    final error = failure;
    if (error != null) {
      throw error;
    }
    return _sale(id: 2);
  }

  @override
  Future<Sale> createCustomerSale(CreateCustomerSaleRequest request) async {
    return _sale(id: 4);
  }

  @override
  Future<Sale> addSaleToArchiveDate(AddArchiveSaleRequest request) async {
    return _sale(id: 3);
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
