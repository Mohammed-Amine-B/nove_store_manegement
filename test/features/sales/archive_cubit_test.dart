import 'package:flutter_test/flutter_test.dart';
import 'package:nove_store_manegement/features/sales/domain/archive_filters.dart';
import 'package:nove_store_manegement/features/sales/domain/archive_sale_row.dart';
import 'package:nove_store_manegement/features/sales/domain/archive_summary.dart';
import 'package:nove_store_manegement/features/sales/domain/sale.dart';
import 'package:nove_store_manegement/features/sales/domain/sale_item.dart';
import 'package:nove_store_manegement/features/sales/domain/sale_repository.dart';
import 'package:nove_store_manegement/features/sales/domain/today_sales_summary.dart';
import 'package:nove_store_manegement/features/sales/presentation/cubit/archive_cubit.dart';
import 'package:nove_store_manegement/features/sales/presentation/cubit/archive_state.dart';

void main() {
  test('loads archive sales and summary', () async {
    final repository = _FakeSaleRepository(
      archiveRows: [_archiveRow(saleId: 1)],
      archiveSummary: const ArchiveSummary(
        totalRevenueMinor: 120,
        salesCount: 1,
        totalItemsSold: 1,
        cancelledSalesCount: 0,
      ),
    );
    final cubit = ArchiveCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.loadArchive(selectedDate: DateTime(2026, 5, 4));

    final state = cubit.state;
    expect(state, isA<ArchiveLoaded>());
    final loaded = state as ArchiveLoaded;
    expect(loaded.sales.single.saleId, 1);
    expect(loaded.summary.totalRevenueMinor, 120);
    expect(repository.selectedDate, DateTime(2026, 5, 4));
  });

  test('applies search and status filters', () async {
    final repository = _FakeSaleRepository(
      archiveRows: [_archiveRow(saleId: 1)],
      archiveSummary: const ArchiveSummary(
        totalRevenueMinor: 120,
        salesCount: 1,
        totalItemsSold: 1,
        cancelledSalesCount: 0,
      ),
    );
    final cubit = ArchiveCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.loadArchive(selectedDate: DateTime(2026, 5, 4));
    await cubit.search('cola');
    await cubit.setStatusFilter(ArchiveSaleStatusFilter.cancelled);

    final state = cubit.state as ArchiveLoaded;
    expect(state.filters.query, 'cola');
    expect(state.filters.status, ArchiveSaleStatusFilter.cancelled);
    expect(repository.filters.query, 'cola');
    expect(repository.filters.status, ArchiveSaleStatusFilter.cancelled);
  });

  test('keeps previous archive data when loading fails', () async {
    final repository = _FakeSaleRepository(
      archiveRows: [_archiveRow(saleId: 1)],
      archiveSummary: const ArchiveSummary(
        totalRevenueMinor: 120,
        salesCount: 1,
        totalItemsSold: 1,
        cancelledSalesCount: 0,
      ),
    );
    final cubit = ArchiveCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.loadArchive(selectedDate: DateTime(2026, 5, 4));
    repository.failure = const SaleFailure('Archive database unavailable.');
    await cubit.search('milk');

    final state = cubit.state;
    expect(state, isA<ArchiveError>());
    final error = state as ArchiveError;
    expect(error.message, 'Archive database unavailable.');
    expect(error.sales.single.saleId, 1);
    expect(error.summary?.totalRevenueMinor, 120);
  });
}

ArchiveSaleRow _archiveRow({required int saleId}) {
  return ArchiveSaleRow(
    saleId: saleId,
    productNameSnapshot: 'Coca Cola 1L',
    categoryNameSnapshot: 'Drinks',
    barcode: '6130012345678',
    quantitySold: 1,
    unitPriceSnapshotMinor: 120,
    totalAmountMinor: 120,
    soldAtMs: DateTime(2026, 5, 4, 9, 14).toUtc().millisecondsSinceEpoch,
    customerDisplayName: 'Walk-in',
    status: SaleStatus.active,
  );
}

class _FakeSaleRepository implements SaleRepository {
  _FakeSaleRepository({
    required this.archiveRows,
    required this.archiveSummary,
  });

  final List<ArchiveSaleRow> archiveRows;
  final ArchiveSummary archiveSummary;
  SaleFailure? failure;
  DateTime? selectedDate;
  ArchiveFilters filters = const ArchiveFilters();

  @override
  Future<List<ArchiveSaleRow>> getSalesForDate({
    required DateTime selectedDate,
    ArchiveFilters filters = const ArchiveFilters(),
  }) async {
    final error = failure;
    if (error != null) {
      throw error;
    }
    this.selectedDate = selectedDate;
    this.filters = filters;
    return archiveRows;
  }

  @override
  Future<ArchiveSummary> getArchiveSummaryForDate({
    required DateTime selectedDate,
  }) async {
    final error = failure;
    if (error != null) {
      throw error;
    }
    return archiveSummary;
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
