import 'archive_filters.dart';
import 'archive_sale_row.dart';
import 'archive_summary.dart';
import 'sale.dart';
import 'today_sales_summary.dart';

abstract interface class SaleRepository {
  Future<List<Sale>> getTodaySales({DateTime? now});

  Future<List<Sale>> getSalesByDateRange({
    required int startMs,
    required int endMs,
  });

  Future<TodaySalesSummary> getTodaySummary({DateTime? now});

  Future<List<ArchiveSaleRow>> getSalesForDate({
    required DateTime selectedDate,
    ArchiveFilters filters = const ArchiveFilters(),
  });

  Future<ArchiveSummary> getArchiveSummaryForDate({
    required DateTime selectedDate,
  });

  Future<Sale> getSaleById(int saleId);
}

class SaleFailure implements Exception {
  const SaleFailure(this.message);

  final String message;

  @override
  String toString() => message;
}
