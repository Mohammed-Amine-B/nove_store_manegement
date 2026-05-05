import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/archive_filters.dart';
import '../../domain/archive_sale_row.dart';
import '../../domain/archive_summary.dart';
import '../../domain/sale_repository.dart';
import 'archive_state.dart';

class ArchiveCubit extends Cubit<ArchiveState> {
  ArchiveCubit({required SaleRepository repository})
    : _repository = repository,
      super(const ArchiveInitial());

  final SaleRepository _repository;

  DateTime _selectedDate = _localDate(DateTime.now());
  ArchiveFilters _filters = const ArchiveFilters();

  Future<void> loadArchive({
    DateTime? selectedDate,
    ArchiveFilters? filters,
  }) async {
    if (selectedDate != null) {
      _selectedDate = _localDate(selectedDate);
    }
    if (filters != null) {
      _filters = filters;
    }

    final previous = _previousData();
    emit(ArchiveLoading(selectedDate: _selectedDate, filters: _filters));
    await _load(previous);
  }

  Future<void> search(String query) {
    return loadArchive(filters: _filters.copyWith(query: query));
  }

  Future<void> setStatusFilter(ArchiveSaleStatusFilter status) {
    return loadArchive(filters: _filters.copyWith(status: status));
  }

  Future<void> clearFilters() {
    return loadArchive(filters: const ArchiveFilters());
  }

  Future<void> _load(_ArchiveData previous) async {
    try {
      final sales = await _repository.getSalesForDate(
        selectedDate: _selectedDate,
        filters: _filters,
      );
      final summary = await _repository.getArchiveSummaryForDate(
        selectedDate: _selectedDate,
      );
      emit(
        ArchiveLoaded(
          selectedDate: _selectedDate,
          filters: _filters,
          sales: sales,
          summary: summary,
        ),
      );
    } on SaleFailure catch (error) {
      emit(
        ArchiveError(
          message: error.message,
          selectedDate: _selectedDate,
          filters: _filters,
          sales: previous.sales,
          summary: previous.summary,
        ),
      );
    } catch (_) {
      emit(
        ArchiveError(
          message: 'Could not load archive sales.',
          selectedDate: _selectedDate,
          filters: _filters,
          sales: previous.sales,
          summary: previous.summary,
        ),
      );
    }
  }

  _ArchiveData _previousData() {
    return switch (state) {
      ArchiveLoaded(:final sales, :final summary) => _ArchiveData(
        sales,
        summary,
      ),
      ArchiveError(:final sales, :final summary) => _ArchiveData(
        sales,
        summary,
      ),
      _ => const _ArchiveData([], null),
    };
  }
}

class _ArchiveData {
  const _ArchiveData(this.sales, this.summary);

  final List<ArchiveSaleRow> sales;
  final ArchiveSummary? summary;
}

DateTime _localDate(DateTime value) {
  final local = value.toLocal();
  return DateTime(local.year, local.month, local.day);
}
