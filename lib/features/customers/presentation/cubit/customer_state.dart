import '../../domain/customer_list_item.dart';

sealed class CustomerState {
  const CustomerState();
}

class CustomerInitial extends CustomerState {
  const CustomerInitial();
}

class CustomerLoading extends CustomerState {
  const CustomerLoading();
}

class CustomerLoaded extends CustomerState {
  const CustomerLoaded({required this.customers, this.message});

  final List<CustomerListItem> customers;
  final String? message;
}

class CustomerError extends CustomerState {
  const CustomerError({required this.message, this.customers = const []});

  final String message;
  final List<CustomerListItem> customers;
}
