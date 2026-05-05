import '../../domain/customer_detail.dart';

sealed class CustomerDetailState {
  const CustomerDetailState();
}

class CustomerDetailInitial extends CustomerDetailState {
  const CustomerDetailInitial();
}

class CustomerDetailLoading extends CustomerDetailState {
  const CustomerDetailLoading();
}

class CustomerDetailLoaded extends CustomerDetailState {
  const CustomerDetailLoaded({required this.detail});

  final CustomerDetail detail;
}

class CustomerDetailError extends CustomerDetailState {
  const CustomerDetailError(this.message);

  final String message;
}
