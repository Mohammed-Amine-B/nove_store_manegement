class TodaySalesSummary {
  const TodaySalesSummary({
    required this.totalRevenueMinor,
    required this.salesCount,
    required this.totalItemsSold,
    required this.cancelledSalesCount,
  });

  final int totalRevenueMinor;
  final int salesCount;
  final int totalItemsSold;
  final int cancelledSalesCount;
}
