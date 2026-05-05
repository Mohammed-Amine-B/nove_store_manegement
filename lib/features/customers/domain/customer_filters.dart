enum CustomerDebtStatusFilter { all, hasDebt, noDebt }

enum CustomerActiveStatusFilter { all, active, inactive }

class CustomerFilters {
  const CustomerFilters({
    this.nameQuery,
    this.phoneQuery,
    this.debtStatus = CustomerDebtStatusFilter.all,
    this.activeStatus = CustomerActiveStatusFilter.all,
  });

  final String? nameQuery;
  final String? phoneQuery;
  final CustomerDebtStatusFilter debtStatus;
  final CustomerActiveStatusFilter activeStatus;

  CustomerFilters copyWith({
    String? nameQuery,
    String? phoneQuery,
    CustomerDebtStatusFilter? debtStatus,
    CustomerActiveStatusFilter? activeStatus,
  }) {
    return CustomerFilters(
      nameQuery: nameQuery ?? this.nameQuery,
      phoneQuery: phoneQuery ?? this.phoneQuery,
      debtStatus: debtStatus ?? this.debtStatus,
      activeStatus: activeStatus ?? this.activeStatus,
    );
  }
}
