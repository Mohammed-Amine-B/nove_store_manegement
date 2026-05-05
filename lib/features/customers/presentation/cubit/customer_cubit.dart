import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/customer.dart';
import '../../domain/customer_filters.dart';
import '../../domain/customer_list_item.dart';
import '../../domain/customer_repository.dart';
import 'customer_state.dart';

class CustomerCubit extends Cubit<CustomerState> {
  CustomerCubit({required CustomerRepository repository})
    : _repository = repository,
      super(const CustomerInitial());

  final CustomerRepository _repository;
  CustomerFilters _filters = const CustomerFilters();

  Future<void> loadCustomers({CustomerFilters? filters}) async {
    if (filters != null) {
      _filters = filters;
    }
    emit(const CustomerLoading());
    await _loadWithFilters(_filters);
  }

  Future<void> searchCustomers(String query) {
    return loadCustomers(
      filters: CustomerFilters(nameQuery: query, phoneQuery: query),
    );
  }

  Future<void> createCustomer(CustomerInput input) async {
    await _runMutation(
      action: () async {
        await _repository.createCustomer(input);
      },
      successMessage: 'Customer created.',
    );
  }

  Future<void> updateCustomer({
    required int customerId,
    required CustomerInput input,
  }) async {
    await _runMutation(
      action: () async {
        await _repository.updateCustomer(customerId: customerId, input: input);
      },
      successMessage: 'Customer updated.',
    );
  }

  Future<void> deactivateCustomer(int customerId) async {
    await _runMutation(
      action: () async {
        await _repository.deactivateCustomer(customerId);
      },
      successMessage: 'Customer deactivated.',
    );
  }

  Future<void> activateCustomer(int customerId) async {
    await _runMutation(
      action: () async {
        await _repository.activateCustomer(customerId);
      },
      successMessage: 'Customer activated.',
    );
  }

  Future<void> deleteCustomer(int customerId) async {
    await _runMutation(
      action: () async {
        final deleted = await _repository.deleteCustomerIfSafe(customerId);
        if (!deleted) {
          throw const CustomerFailure(
            'Customer has sales or payment history and cannot be deleted.',
          );
        }
      },
      successMessage: 'Customer deleted.',
    );
  }

  Future<bool> canHardDeleteCustomer(int customerId) {
    return _repository.canHardDeleteCustomer(customerId);
  }

  Future<void> _loadWithFilters(
    CustomerFilters filters, {
    String? message,
  }) async {
    try {
      final customers = await _repository.getCustomers(filters: filters);
      emit(CustomerLoaded(customers: customers, message: message));
    } on CustomerFailure catch (error) {
      emit(CustomerError(message: error.message));
    } catch (_) {
      emit(const CustomerError(message: 'Could not load customers.'));
    }
  }

  Future<void> _runMutation({
    required Future<void> Function() action,
    required String successMessage,
  }) async {
    final previousCustomers = switch (state) {
      CustomerLoaded(:final customers) => customers,
      CustomerError(:final customers) => customers,
      _ => const <CustomerListItem>[],
    };

    try {
      await action();
      await _loadWithFilters(_filters, message: successMessage);
    } on CustomerFailure catch (error) {
      emit(CustomerError(message: error.message, customers: previousCustomers));
    } catch (_) {
      emit(
        CustomerError(
          message: 'Customer operation failed.',
          customers: previousCustomers,
        ),
      );
    }
  }
}
