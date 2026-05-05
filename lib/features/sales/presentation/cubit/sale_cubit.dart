import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/create_sale_request.dart';
import '../../domain/sale.dart';
import '../../domain/sale_repository.dart';
import '../../domain/sale_transaction_service.dart';
import '../../domain/today_sales_summary.dart';
import 'sale_state.dart';

class SaleCubit extends Cubit<SaleState> {
  SaleCubit({
    required SaleRepository repository,
    required SaleTransactionService transactionService,
  }) : _repository = repository,
       _transactionService = transactionService,
       super(const SaleInitial());

  final SaleRepository _repository;
  final SaleTransactionService _transactionService;

  Future<void> loadTodaySales({DateTime? now}) async {
    emit(const SaleLoading());
    await _loadToday(now: now);
  }

  Future<void> createNormalSale(CreateSaleRequest request) async {
    final previous = _previousData();

    try {
      await _transactionService.createNormalSale(request);
      await _loadToday(message: 'Sale created.');
    } on SaleFailure catch (error) {
      emit(
        SaleError(
          message: error.message,
          sales: previous.sales,
          summary: previous.summary,
        ),
      );
    } catch (_) {
      emit(
        SaleError(
          message: 'Could not create sale.',
          sales: previous.sales,
          summary: previous.summary,
        ),
      );
    }
  }

  Future<void> _loadToday({DateTime? now, String? message}) async {
    try {
      final sales = await _repository.getTodaySales(now: now);
      final summary = await _repository.getTodaySummary(now: now);
      emit(SaleLoaded(sales: sales, summary: summary, message: message));
    } on SaleFailure catch (error) {
      emit(SaleError(message: error.message));
    } catch (_) {
      emit(const SaleError(message: 'Could not load today sales.'));
    }
  }

  _SaleData _previousData() {
    return switch (state) {
      SaleLoaded(:final sales, :final summary) => _SaleData(sales, summary),
      SaleError(:final sales, :final summary) => _SaleData(sales, summary),
      _ => const _SaleData([], null),
    };
  }
}

class _SaleData {
  const _SaleData(this.sales, this.summary);

  final List<Sale> sales;
  final TodaySalesSummary? summary;
}
