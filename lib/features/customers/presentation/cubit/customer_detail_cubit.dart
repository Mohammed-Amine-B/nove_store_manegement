import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/customer_repository.dart';
import 'customer_detail_state.dart';

class CustomerDetailCubit extends Cubit<CustomerDetailState> {
  CustomerDetailCubit({required CustomerRepository repository})
    : _repository = repository,
      super(const CustomerDetailInitial());

  final CustomerRepository _repository;

  Future<void> loadCustomerDetail(int customerId) async {
    emit(const CustomerDetailLoading());
    try {
      final detail = await _repository.getCustomerDetail(customerId);
      emit(CustomerDetailLoaded(detail: detail));
    } on CustomerFailure catch (error) {
      emit(CustomerDetailError(error.message));
    } catch (_) {
      emit(const CustomerDetailError('Could not load customer details.'));
    }
  }
}
