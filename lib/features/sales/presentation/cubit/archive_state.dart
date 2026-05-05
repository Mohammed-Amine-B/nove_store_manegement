import '../../domain/archive_filters.dart';
import '../../domain/archive_sale_row.dart';
import '../../domain/archive_summary.dart';

sealed class ArchiveState {
  const ArchiveState();
}

class ArchiveInitial extends ArchiveState {
  const ArchiveInitial();
}

class ArchiveLoading extends ArchiveState {
  const ArchiveLoading({
    required this.selectedDate,
    this.filters = const ArchiveFilters(),
  });

  final DateTime selectedDate;
  final ArchiveFilters filters;
}

class ArchiveLoaded extends ArchiveState {
  const ArchiveLoaded({
    required this.selectedDate,
    required this.filters,
    required this.sales,
    required this.summary,
  });

  final DateTime selectedDate;
  final ArchiveFilters filters;
  final List<ArchiveSaleRow> sales;
  final ArchiveSummary summary;
}

class ArchiveError extends ArchiveState {
  const ArchiveError({
    required this.message,
    required this.selectedDate,
    this.filters = const ArchiveFilters(),
    this.sales = const [],
    this.summary,
  });

  final String message;
  final DateTime selectedDate;
  final ArchiveFilters filters;
  final List<ArchiveSaleRow> sales;
  final ArchiveSummary? summary;
}
