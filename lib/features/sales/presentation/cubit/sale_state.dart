import '../../domain/sale.dart';
import '../../domain/today_sales_summary.dart';

sealed class SaleState {
  const SaleState();
}

class SaleInitial extends SaleState {
  const SaleInitial();
}

class SaleLoading extends SaleState {
  const SaleLoading();
}

class SaleLoaded extends SaleState {
  const SaleLoaded({required this.sales, required this.summary, this.message});

  final List<Sale> sales;
  final TodaySalesSummary summary;
  final String? message;
}

class SaleError extends SaleState {
  const SaleError({required this.message, this.sales = const [], this.summary});

  final String message;
  final List<Sale> sales;
  final TodaySalesSummary? summary;
}
