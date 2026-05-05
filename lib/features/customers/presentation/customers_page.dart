import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/app_theme.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_dialog.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_loading_state.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../../../core/widgets/app_summary_card.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/data_table_container.dart';
import '../../../core/widgets/page_header.dart';
import '../../products/domain/product.dart';
import '../../products/domain/product_filters.dart';
import '../../products/domain/product_repository.dart';
import '../../sales/domain/create_customer_sale_request.dart';
import '../../sales/domain/sale_repository.dart';
import '../../sales/domain/sale_transaction_service.dart';
import '../domain/customer.dart';
import '../domain/customer_filters.dart';
import '../domain/customer_list_item.dart';
import '../domain/customer_repository.dart';
import 'cubit/customer_cubit.dart';
import 'cubit/customer_detail_cubit.dart';
import 'cubit/customer_state.dart';
import 'customer_detail_page.dart';

class CustomersPage extends StatefulWidget {
  const CustomersPage({
    this.productRepository,
    this.saleTransactionService,
    super.key,
  });

  final ProductRepository? productRepository;
  final SaleTransactionService? saleTransactionService;

  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  _CustomerRow? _selectedCustomer;

  @override
  Widget build(BuildContext context) {
    final selectedCustomer = _selectedCustomer;
    if (selectedCustomer != null) {
      return BlocProvider(
        create: (_) =>
            CustomerDetailCubit(repository: context.read<CustomerRepository>())
              ..loadCustomerDetail(selectedCustomer.databaseId),
        child: Builder(
          builder: (detailContext) => CustomerDetailPage(
            customer: CustomerDetailMockData(
              id: selectedCustomer.id,
              name: selectedCustomer.name,
              phone: selectedCustomer.phone,
              note: selectedCustomer.note,
              isActive: selectedCustomer.isActive,
              totalDebt: selectedCustomer.totalDebt,
              totalPaid: selectedCustomer.totalPaid,
              salesCount: selectedCustomer.salesCount,
              lastSale: selectedCustomer.lastSale,
            ),
            onBack: () => setState(() => _selectedCustomer = null),
            onEditCustomer: () =>
                _showCustomerFormDialog(detailContext, selectedCustomer),
            onPayment: () => _showPaymentLaterMessage(detailContext),
            onCustomerSale: () => _showCustomerSaleDialog(
              detailContext,
              selectedCustomer,
              productRepository: widget.productRepository,
              saleTransactionService: widget.saleTransactionService,
              onSuccess: () async {
                final customerCubit = detailContext.read<CustomerCubit>();
                final detailCubit = detailContext.read<CustomerDetailCubit>();
                await customerCubit.loadCustomers();
                await detailCubit.loadCustomerDetail(
                  selectedCustomer.databaseId,
                );
              },
            ),
            onVoidPayment: () => _showVoidLaterMessage(detailContext),
          ),
        ),
      );
    }

    return BlocConsumer<CustomerCubit, CustomerState>(
      listener: (context, state) {
        if (state case CustomerLoaded(:final message) when message != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
        }
        if (state case CustomerError(:final message)) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
        }
      },
      builder: (context, state) {
        final rows = _rowsFromState(state);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PageHeader(
              title: 'Customers',
              subtitle:
                  'Manage customers, debts, payments, and customer sales.',
              actions: [
                AppButton(
                  label: 'Quick Payment',
                  icon: Icons.payments_outlined,
                  tone: AppButtonTone.secondary,
                  onPressed: () => _showPaymentLaterMessage(context),
                ),
                AppButton(
                  label: 'Add Customer',
                  icon: Icons.person_add_alt_1_outlined,
                  onPressed: () => _showCustomerFormDialog(context, null),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _CustomerSummaryGrid(customers: rows),
            const SizedBox(height: 18),
            const _CustomerFilters(),
            const SizedBox(height: 18),
            if (state is CustomerLoading && rows.isEmpty)
              const _StateCard(
                child: AppLoadingState(message: 'Loading customers...'),
              )
            else if (state is CustomerError && rows.isEmpty)
              AppEmptyState(
                title: 'Could not load customers',
                message: state.message,
                icon: Icons.storage_outlined,
              )
            else if (rows.isEmpty)
              const AppEmptyState(
                title: 'No customers yet',
                message: 'Add the first customer account.',
                icon: Icons.person_off_outlined,
              )
            else
              _CustomersTable(
                customers: rows,
                onDetails: (customer) =>
                    setState(() => _selectedCustomer = customer),
                onCustomerSale: (customer) => _showCustomerSaleDialog(
                  context,
                  customer,
                  productRepository: widget.productRepository,
                  saleTransactionService: widget.saleTransactionService,
                  onSuccess: () =>
                      context.read<CustomerCubit>().loadCustomers(),
                ),
                onPayment: (_) => _showPaymentLaterMessage(context),
                onEdit: (customer) =>
                    _showCustomerFormDialog(context, customer),
                onDeactivate: (customer) =>
                    _showDeactivateDialog(context, customer),
              ),
            const SizedBox(height: 24),
            _DialogPreviewSection(
              customer: rows.isEmpty ? _previewCustomer : rows.first,
              onAddCustomer: () => _showCustomerFormDialog(context, null),
              onPayment: () => _showQuickPaymentDialog(
                context,
                rows.isEmpty ? _previewCustomer : rows.first,
              ),
              onCustomerSale: () => _showCustomerSaleDialog(
                context,
                rows.isEmpty ? _previewCustomer : rows.first,
                productRepository: widget.productRepository,
                saleTransactionService: widget.saleTransactionService,
                onSuccess: () => context.read<CustomerCubit>().loadCustomers(),
              ),
              onVoidPayment: () => _showVoidPaymentDialog(context),
              onDeactivate: () => _showDeactivateDialog(
                context,
                rows.isEmpty ? _previewCustomer : rows.first,
              ),
            ),
          ],
        );
      },
    );
  }

  List<_CustomerRow> _rowsFromState(CustomerState state) {
    final items = switch (state) {
      CustomerLoaded(:final customers) => customers,
      CustomerError(:final customers) => customers,
      _ => const <CustomerListItem>[],
    };
    return items.map(_CustomerRow.fromListItem).toList();
  }
}

class _CustomerSummaryGrid extends StatelessWidget {
  const _CustomerSummaryGrid({required this.customers});

  final List<_CustomerRow> customers;

  @override
  Widget build(BuildContext context) {
    final totalCustomers = customers.length;
    final withDebt = customers
        .where((customer) => customer.totalDebt > 0)
        .length;
    final totalDebt = customers.fold<int>(
      0,
      (sum, customer) => sum + customer.totalDebt,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1120
            ? 4
            : constraints.maxWidth >= 720
            ? 2
            : 1;
        return GridView.count(
          crossAxisCount: columns,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: columns == 4
              ? 2.2
              : columns == 2
              ? 2.55
              : 3.3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            AppSummaryCard(
              label: 'Total Customers',
              value: '$totalCustomers',
              detail: 'All customer accounts',
              icon: Icons.group_outlined,
              accentColor: AppTheme.primary,
            ),
            AppSummaryCard(
              label: 'With Debt',
              value: '$withDebt',
              detail: 'Outstanding balance',
              icon: Icons.error_outline,
              accentColor: AppTheme.danger,
            ),
            AppSummaryCard(
              label: 'Total Debt',
              value: _formatMoney(totalDebt),
              detail: 'Account-level debt',
              icon: Icons.monetization_on_outlined,
              accentColor: const Color(0xFFD97706),
            ),
            const AppSummaryCard(
              label: 'Payments Today',
              value: 'Later',
              detail: 'Payment phase pending',
              icon: Icons.account_balance_wallet_outlined,
              accentColor: Color(0xFF059669),
            ),
          ],
        );
      },
    );
  }
}

class _CustomerFilters extends StatefulWidget {
  const _CustomerFilters();

  @override
  State<_CustomerFilters> createState() => _CustomerFiltersState();
}

class _CustomerFiltersState extends State<_CustomerFilters> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  CustomerDebtStatusFilter _debtStatus = CustomerDebtStatusFilter.all;
  CustomerActiveStatusFilter _activeStatus = CustomerActiveStatusFilter.all;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 980;
          final children = [
            AppTextField(
              hintText: 'Customer name',
              controller: _nameController,
              onChanged: (_) => _applyFilters(),
            ),
            AppTextField(
              hintText: 'Phone number',
              controller: _phoneController,
              onChanged: (_) => _applyFilters(),
            ),
            AppDropdown(
              value: _debtStatusLabel(_debtStatus),
              items: const ['All debt', 'Has debt', 'No debt'],
              onChanged: (value) {
                setState(() => _debtStatus = _debtStatusFromLabel(value));
                _applyFilters();
              },
            ),
            AppDropdown(
              value: _activeStatusLabel(_activeStatus),
              items: const ['All status', 'Active', 'Inactive'],
              onChanged: (value) {
                setState(() => _activeStatus = _activeStatusFromLabel(value));
                _applyFilters();
              },
            ),
            AppButton(label: 'Apply Filters', onPressed: _applyFilters),
            AppButton(
              label: 'Reset Filters',
              icon: Icons.filter_list_outlined,
              tone: AppButtonTone.secondary,
              onPressed: _resetFilters,
            ),
          ];
          if (narrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children
                  .expand((child) => [child, const SizedBox(height: 12)])
                  .take(children.length * 2 - 1)
                  .toList(),
            );
          }
          return Row(
            children: children
                .map(
                  (child) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: child,
                    ),
                  ),
                )
                .toList(),
          );
        },
      ),
    );
  }

  void _applyFilters() {
    context.read<CustomerCubit>().loadCustomers(
      filters: CustomerFilters(
        nameQuery: _nameController.text,
        phoneQuery: _phoneController.text,
        debtStatus: _debtStatus,
        activeStatus: _activeStatus,
      ),
    );
  }

  void _resetFilters() {
    _nameController.clear();
    _phoneController.clear();
    setState(() {
      _debtStatus = CustomerDebtStatusFilter.all;
      _activeStatus = CustomerActiveStatusFilter.all;
    });
    context.read<CustomerCubit>().loadCustomers(
      filters: const CustomerFilters(),
    );
  }
}

class _CustomersTable extends StatelessWidget {
  const _CustomersTable({
    required this.customers,
    required this.onDetails,
    required this.onCustomerSale,
    required this.onPayment,
    required this.onEdit,
    required this.onDeactivate,
  });

  final List<_CustomerRow> customers;
  final ValueChanged<_CustomerRow> onDetails;
  final ValueChanged<_CustomerRow> onCustomerSale;
  final ValueChanged<_CustomerRow> onPayment;
  final ValueChanged<_CustomerRow> onEdit;
  final ValueChanged<_CustomerRow> onDeactivate;

  @override
  Widget build(BuildContext context) {
    return AppDataTableContainer(
      child: SizedBox(
        width: 1720,
        child: Column(
          children: [
            DataTable(
              columnSpacing: 22,
              headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
              headingTextStyle: const TextStyle(
                color: AppTheme.slate500,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: .4,
              ),
              dataTextStyle: const TextStyle(
                color: AppTheme.slate700,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              columns: const [
                DataColumn(label: Text('CUSTOMER')),
                DataColumn(label: Text('PHONE')),
                DataColumn(label: Text('TOTAL DEBT'), numeric: true),
                DataColumn(label: Text('TOTAL PAID'), numeric: true),
                DataColumn(label: Text('SALES COUNT'), numeric: true),
                DataColumn(label: Text('LAST SALE')),
                DataColumn(label: Text('STATUS')),
                DataColumn(label: Text('ACTIONS')),
              ],
              rows: customers.map(_row).toList(),
            ),
            const _CustomersPaginationFooter(),
          ],
        ),
      ),
    );
  }

  DataRow _row(_CustomerRow customer) {
    return DataRow(
      color: WidgetStateProperty.resolveWith(
        (_) => customer.isActive ? Colors.white : const Color(0xFFF8FAFC),
      ),
      cells: [
        DataCell(_CustomerIdentity(customer: customer)),
        DataCell(Text(customer.phone ?? 'No phone')),
        DataCell(
          Text(
            _formatMoney(customer.totalDebt),
            style: TextStyle(
              color: customer.totalDebt > 0
                  ? AppTheme.danger
                  : AppTheme.slate500,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        DataCell(Text(_formatMoney(customer.totalPaid))),
        DataCell(Text('${customer.salesCount}')),
        DataCell(Text(customer.lastSale)),
        DataCell(
          customer.isActive
              ? const AppStatusBadge.active()
              : const AppStatusBadge(
                  label: 'Inactive',
                  backgroundColor: Color(0xFFE2E8F0),
                  foregroundColor: AppTheme.slate500,
                ),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ActionIcon(
                tooltip: 'Open Details',
                icon: Icons.visibility_outlined,
                onPressed: () => onDetails(customer),
              ),
              _ActionIcon(
                tooltip: 'New Customer Sale',
                icon: Icons.shopping_cart_checkout_outlined,
                onPressed: () => onCustomerSale(customer),
              ),
              _ActionIcon(
                tooltip: customer.totalDebt == 0
                    ? 'Quick Payment / فارسمو (0 Debt)'
                    : 'Quick Payment / فارسمو',
                icon: Icons.add_card_outlined,
                onPressed: customer.totalDebt == 0
                    ? null
                    : () => onPayment(customer),
                color: const Color(0xFF059669),
              ),
              _ActionIcon(
                tooltip: 'Edit',
                icon: Icons.edit_outlined,
                onPressed: () => onEdit(customer),
              ),
              _ActionIcon(
                tooltip: customer.isActive ? 'Deactivate' : 'Activate',
                icon: customer.isActive
                    ? Icons.block_outlined
                    : Icons.check_circle_outline,
                onPressed: () => onDeactivate(customer),
                color: customer.isActive
                    ? AppTheme.danger
                    : const Color(0xFF059669),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CustomerIdentity extends StatelessWidget {
  const _CustomerIdentity({required this.customer});

  final _CustomerRow customer;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: customer.color,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            customer.initials,
            style: TextStyle(
              color: customer.foreground,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                customer.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.slate900,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'ID: ${customer.id}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppTheme.slate500, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.color = AppTheme.primary,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon),
      color: onPressed == null ? AppTheme.slate200 : color,
      iconSize: 18,
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
    );
  }
}

class _CustomersPaginationFooter extends StatelessWidget {
  const _CustomersPaginationFooter();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(top: BorderSide(color: AppTheme.slate200)),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Showing 5 of 84 customers',
              style: TextStyle(color: AppTheme.slate500, fontSize: 12),
            ),
          ),
          OutlinedButton(onPressed: null, child: const Text('Previous')),
          const SizedBox(width: 8),
          FilledButton(onPressed: () {}, child: const Text('1')),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: () {}, child: const Text('2')),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: null, child: const Text('Next')),
        ],
      ),
    );
  }
}

class _DialogPreviewSection extends StatelessWidget {
  const _DialogPreviewSection({
    required this.customer,
    required this.onAddCustomer,
    required this.onPayment,
    required this.onCustomerSale,
    required this.onVoidPayment,
    required this.onDeactivate,
  });

  final _CustomerRow customer;
  final VoidCallback onAddCustomer;
  final VoidCallback onPayment;
  final VoidCallback onCustomerSale;
  final VoidCallback onVoidPayment;
  final VoidCallback onDeactivate;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Dialog & State Previews',
          style: TextStyle(
            color: AppTheme.slate900,
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            AppButton(
              label: 'Add/Edit Customer Dialog',
              onPressed: onAddCustomer,
            ),
            AppButton(label: 'Payment / فارسمو Dialog', onPressed: onPayment),
            AppButton(label: 'Customer Sale Dialog', onPressed: onCustomerSale),
            AppButton(
              label: 'Void Payment Dialog',
              tone: AppButtonTone.danger,
              onPressed: onVoidPayment,
            ),
            AppButton(
              label: 'Deactivate Warning',
              tone: AppButtonTone.secondary,
              onPressed: onDeactivate,
            ),
          ],
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900 ? 3 : 1;
            return GridView.count(
              crossAxisCount: columns,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: columns == 3 ? 1.75 : 3.4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: const [
                _StateCard(
                  child: AppLoadingState(message: 'Loading customers...'),
                ),
                _StateCard(
                  child: AppEmptyState(
                    title: 'No customers yet',
                    message: 'Add the first customer account.',
                    icon: Icons.person_off_outlined,
                  ),
                ),
                _StateCard(
                  child: AppEmptyState(
                    title: 'Could not load customers',
                    message: 'A local database error occurred.',
                    icon: Icons.storage_outlined,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        const Center(
          child: Text(
            'Local changes will be saved immediately to the device database later.',
            style: TextStyle(color: AppTheme.slate500, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

class _StateCard extends StatelessWidget {
  const _StateCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: child,
    );
  }
}

Future<void> _showCustomerFormDialog(
  BuildContext context,
  _CustomerRow? customer,
) {
  final cubit = context.read<CustomerCubit>();
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      child: BlocProvider.value(
        value: cubit,
        child: AppDialogFrame(
          title: customer == null ? 'Add Customer' : 'Edit Customer',
          width: 560,
          child: _CustomerFormDialog(customer: customer),
        ),
      ),
    ),
  );
}

class _CustomerFormDialog extends StatelessWidget {
  const _CustomerFormDialog({required this.customer});

  final _CustomerRow? customer;

  @override
  Widget build(BuildContext context) {
    return _CustomerFormDialogBody(customer: customer);
  }
}

class _CustomerFormDialogBody extends StatefulWidget {
  const _CustomerFormDialogBody({required this.customer});

  final _CustomerRow? customer;

  @override
  State<_CustomerFormDialogBody> createState() =>
      _CustomerFormDialogBodyState();
}

class _CustomerFormDialogBodyState extends State<_CustomerFormDialogBody> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _noteController;
  late bool _isActive;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final customer = widget.customer;
    _nameController = TextEditingController(text: customer?.name ?? '');
    _phoneController = TextEditingController(text: customer?.phone ?? '');
    _noteController = TextEditingController(text: customer?.note ?? '');
    _isActive = customer?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customer = widget.customer;
    final isEdit = customer != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isEdit) ...[
          _ReadonlyField(label: 'Customer ID', value: customer.id),
          const SizedBox(height: 12),
        ],
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _isActive,
          onChanged: (value) => setState(() => _isActive = value ?? true),
          title: const Text('Active account'),
          controlAffinity: ListTileControlAffinity.leading,
        ),
        TextField(
          decoration: const InputDecoration(labelText: 'Full Name *'),
          controller: _nameController,
        ),
        const SizedBox(height: 12),
        TextField(
          decoration: const InputDecoration(labelText: 'Phone optional'),
          controller: _phoneController,
        ),
        const SizedBox(height: 12),
        TextField(
          minLines: 3,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Internal Note optional',
          ),
          controller: _noteController,
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          Text(
            _errorMessage!,
            style: const TextStyle(
              color: AppTheme.danger,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        if (isEdit) ...[
          const SizedBox(height: 12),
          const Row(
            children: [
              Expanded(
                child: Text('Created: May 1, 2026', style: _metaTextStyle),
              ),
              Text('Updated: May 4, 2026', style: _metaTextStyle),
            ],
          ),
        ],
        const SizedBox(height: 18),
        _DialogActions(primaryLabel: 'Save', onPrimary: _save),
      ],
    );
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorMessage = 'Customer name is required.');
      return;
    }

    final cubit = context.read<CustomerCubit>();
    final input = CustomerInput(
      name: _nameController.text,
      phone: _phoneController.text,
      note: _noteController.text,
      isActive: _isActive,
    );
    final customer = widget.customer;
    if (customer == null) {
      await cubit.createCustomer(input);
    } else {
      await cubit.updateCustomer(customerId: customer.databaseId, input: input);
    }

    if (!mounted) {
      return;
    }
    if (cubit.state is CustomerError) {
      final state = cubit.state as CustomerError;
      setState(() => _errorMessage = state.message);
      return;
    }
    Navigator.of(context).pop();
  }
}

Future<void> _showQuickPaymentDialog(
  BuildContext context,
  _CustomerRow customer,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      child: AppDialogFrame(
        title: 'Customer Payment / فارسمو',
        width: 560,
        child: _QuickPaymentDialog(customer: customer),
      ),
    ),
  );
}

class _QuickPaymentDialog extends StatelessWidget {
  const _QuickPaymentDialog({required this.customer});

  final _CustomerRow customer;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InfoStrip(
          leftLabel: 'Customer',
          leftValue: '${customer.name} (${customer.id})',
          rightLabel: 'Current Debt',
          rightValue: _formatMoney(customer.totalDebt),
          danger: customer.totalDebt > 0,
        ),
        const SizedBox(height: 12),
        const TextField(
          decoration: InputDecoration(labelText: 'Payment amount (DA) *'),
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 12),
        const TextField(
          decoration: InputDecoration(labelText: 'Paid at date/time'),
        ),
        const SizedBox(height: 12),
        const TextField(
          decoration: InputDecoration(labelText: 'Internal note'),
        ),
        const SizedBox(height: 12),
        const _HintBox(
          message:
              'Payment is documented with exact date/time. Wrong payments are voided later with PIN and reason, not deleted.',
        ),
        const SizedBox(height: 18),
        _DialogActions(
          primaryLabel: 'Save Payment',
          onPrimary: () => _showMockMessage(context),
        ),
      ],
    );
  }
}

Future<void> _showCustomerSaleDialog(
  BuildContext context,
  _CustomerRow customer, {
  required ProductRepository? productRepository,
  required SaleTransactionService? saleTransactionService,
  required Future<void> Function() onSuccess,
}) {
  if (productRepository == null || saleTransactionService == null) {
    _showCustomerSaleLaterMessage(context);
    return Future.value();
  }
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      child: AppDialogFrame(
        title: 'New Customer Sale',
        width: 760,
        child: _CustomerSaleDialog(
          customer: customer,
          productRepository: productRepository,
          saleTransactionService: saleTransactionService,
          onSuccess: onSuccess,
        ),
      ),
    ),
  );
}

class _CustomerSaleDialog extends StatefulWidget {
  const _CustomerSaleDialog({
    required this.customer,
    required this.productRepository,
    required this.saleTransactionService,
    required this.onSuccess,
  });

  final _CustomerRow customer;
  final ProductRepository productRepository;
  final SaleTransactionService saleTransactionService;
  final Future<void> Function() onSuccess;

  @override
  State<_CustomerSaleDialog> createState() => _CustomerSaleDialogState();
}

class _CustomerSaleDialogState extends State<_CustomerSaleDialog> {
  final _searchController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _unitPriceController = TextEditingController();
  final _paidAmountController = TextEditingController(text: '0');
  late final TextEditingController _soldAtController;
  List<Product> _products = const [];
  Product? _selectedProduct;
  String? _errorMessage;
  bool _isLoadingProducts = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _soldAtController = TextEditingController(
      text: _formatDateTimeInput(DateTime.now()),
    );
    _searchController.addListener(() => setState(() {}));
    _quantityController.addListener(() => setState(() {}));
    _unitPriceController.addListener(() => setState(() {}));
    _paidAmountController.addListener(() => setState(() {}));
    _loadProducts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _quantityController.dispose();
    _unitPriceController.dispose();
    _paidAmountController.dispose();
    _soldAtController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    try {
      final products = await widget.productRepository.getProducts(
        filters: const ProductFilters(
          activeStatus: ProductActiveStatusFilter.active,
        ),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _products = products.where((product) => product.isActive).toList();
        _isLoadingProducts = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = 'Could not load active products.';
        _isLoadingProducts = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final customer = widget.customer;
    final selectedProduct = _selectedProduct;
    final quantity = _parseWholeNumber(_quantityController.text) ?? 0;
    final unitPrice = _parseWholeNumber(_unitPriceController.text) ?? 0;
    final paidAmount = _parseWholeNumber(_paidAmountController.text) ?? 0;
    final totalAmount = quantity * unitPrice;
    final remainingAmount = totalAmount - paidAmount;
    final status = _paymentStatus(
      paidAmount: paidAmount,
      remainingAmount: remainingAmount,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InfoStrip(
          leftLabel: 'Customer',
          leftValue: '${customer.name} (${customer.id})',
          rightLabel: 'Current Debt',
          rightValue: _formatMoney(customer.totalDebt),
          danger: customer.totalDebt > 0,
        ),
        const SizedBox(height: 12),
        AppTextField.search(
          controller: _searchController,
          hintText: 'Search product by name or barcode...',
        ),
        if (_isLoadingProducts) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(minHeight: 2),
        ] else ...[
          const SizedBox(height: 8),
          _ProductSearchResults(
            products: _visibleProducts,
            selectedProduct: selectedProduct,
            onSelected: _selectProduct,
          ),
        ],
        const SizedBox(height: 12),
        _ProductPreview(product: selectedProduct),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _unitPriceController,
                decoration: const InputDecoration(
                  labelText: 'Sale unit price',
                  suffixText: 'DA',
                ),
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _quantityController,
                decoration: const InputDecoration(labelText: 'Quantity'),
                keyboardType: TextInputType.number,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _TotalStrip(total: _formatMoney(totalAmount)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _paidAmountController,
                decoration: const InputDecoration(
                  labelText: 'Paid amount',
                  suffixText: 'DA',
                ),
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ReadonlyField(
                label: 'Remaining debt',
                value: _formatMoney(remainingAmount < 0 ? 0 : remainingAmount),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _ReadonlyField(label: 'Payment status', value: status),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _soldAtController,
                decoration: const InputDecoration(
                  labelText: 'Sold at',
                  helperText: 'yyyy-MM-dd HH:mm',
                ),
              ),
            ),
          ],
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          Text(
            _errorMessage!,
            style: const TextStyle(
              color: AppTheme.danger,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
        const SizedBox(height: 18),
        _DialogActions(
          primaryLabel: _isSaving ? 'Saving...' : 'Confirm Sale',
          onPrimary: _isSaving ? null : _confirmSale,
        ),
      ],
    );
  }

  List<Product> get _visibleProducts {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      return _products.take(5).toList();
    }
    return _products
        .where(
          (product) =>
              product.name.toLowerCase().contains(query) ||
              (product.barcode?.toLowerCase().contains(query) ?? false),
        )
        .take(5)
        .toList();
  }

  void _selectProduct(Product product) {
    setState(() {
      _selectedProduct = product;
      _unitPriceController.text = product.sellingPriceMinor.toString();
      _errorMessage = null;
    });
  }

  Future<void> _confirmSale() async {
    final request = _buildRequest();
    if (request == null) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      await widget.saleTransactionService.createCustomerSale(request);
      await widget.onSuccess();
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Customer sale created.')));
    } on SaleFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.message;
        _isSaving = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = 'Could not create customer sale.';
        _isSaving = false;
      });
    }
  }

  CreateCustomerSaleRequest? _buildRequest() {
    final product = _selectedProduct;
    if (product == null) {
      setState(() => _errorMessage = 'Product is required.');
      return null;
    }
    if (!product.isActive) {
      setState(() => _errorMessage = 'Product is inactive.');
      return null;
    }

    final quantity = _parseWholeNumber(_quantityController.text);
    if (quantity == null || quantity <= 0) {
      setState(() => _errorMessage = 'Quantity must be greater than 0.');
      return null;
    }
    if (quantity > product.quantity) {
      setState(() => _errorMessage = 'Not enough stock available.');
      return null;
    }

    final unitPrice = _parseWholeNumber(_unitPriceController.text);
    if (unitPrice == null) {
      setState(() => _errorMessage = 'Sale price must be a whole DA amount.');
      return null;
    }

    final paidAmount = _parseWholeNumber(_paidAmountController.text);
    if (paidAmount == null) {
      setState(() => _errorMessage = 'Paid amount must be a whole DA amount.');
      return null;
    }

    final totalAmount = quantity * unitPrice;
    if (paidAmount > totalAmount) {
      setState(() => _errorMessage = 'Paid amount cannot exceed total.');
      return null;
    }

    final soldAt = _parseDateTimeInput(_soldAtController.text);
    if (soldAt == null) {
      setState(() => _errorMessage = 'Sold at must use yyyy-MM-dd HH:mm.');
      return null;
    }

    return CreateCustomerSaleRequest(
      customerId: widget.customer.databaseId,
      productId: product.id,
      quantity: quantity,
      unitPriceMinor: unitPrice,
      paidAmountMinor: paidAmount,
      soldAtMs: soldAt.toUtc().millisecondsSinceEpoch,
    );
  }
}

Future<void> _showVoidPaymentDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      child: AppDialogFrame(
        title: 'Void Payment',
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              Icons.warning_amber_outlined,
              size: 52,
              color: AppTheme.danger,
            ),
            const SizedBox(height: 12),
            const Text(
              'This payment will be marked as voided, not deleted. PIN and reason are required later.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.slate700,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            const TextField(
              obscureText: true,
              decoration: InputDecoration(labelText: 'Manager PIN'),
            ),
            const SizedBox(height: 12),
            const TextField(
              minLines: 3,
              maxLines: 4,
              decoration: InputDecoration(labelText: 'Reason for void'),
            ),
            const SizedBox(height: 18),
            _DialogActions(
              primaryLabel: 'Confirm Void Payment',
              primaryTone: AppButtonTone.danger,
              onPrimary: () => _showMockMessage(context),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _showDeactivateDialog(
  BuildContext context,
  _CustomerRow customer,
) {
  final cubit = context.read<CustomerCubit>();
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      child: BlocProvider.value(
        value: cubit,
        child: AppDialogFrame(
          title: customer.isActive
              ? 'Deactivate Customer'
              : 'Activate Customer',
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.warning_amber_outlined,
                size: 52,
                color: Color(0xFFD97706),
              ),
              const SizedBox(height: 12),
              Text(
                customer.isActive
                    ? 'This customer has sales or payment history, so they will be deactivated instead of deleted.'
                    : 'This customer account will be activated.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.slate700,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 18),
              _DialogActions(
                primaryLabel: customer.isActive
                    ? 'Confirm Deactivate'
                    : 'Confirm Activate',
                primaryTone: customer.isActive
                    ? AppButtonTone.danger
                    : AppButtonTone.primary,
                onPrimary: () async {
                  final dialogCubit = context.read<CustomerCubit>();
                  if (customer.isActive) {
                    await dialogCubit.deactivateCustomer(customer.databaseId);
                  } else {
                    await dialogCubit.activateCustomer(customer.databaseId);
                  }
                  if (!context.mounted) {
                    return;
                  }
                  if (dialogCubit.state is! CustomerError) {
                    Navigator.of(context).pop();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _InfoStrip extends StatelessWidget {
  const _InfoStrip({
    required this.leftLabel,
    required this.leftValue,
    required this.rightLabel,
    required this.rightValue,
    this.danger = false,
  });

  final String leftLabel;
  final String leftValue;
  final String rightLabel;
  final String rightValue;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: danger ? const Color(0xFFFEF2F2) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: danger ? const Color(0xFFFECACA) : AppTheme.slate200,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _LabelValue(label: leftLabel, value: leftValue),
          ),
          _LabelValue(
            label: rightLabel,
            value: rightValue,
            alignEnd: true,
            valueColor: danger ? AppTheme.danger : AppTheme.slate900,
          ),
        ],
      ),
    );
  }
}

class _LabelValue extends StatelessWidget {
  const _LabelValue({
    required this.label,
    required this.value,
    this.alignEnd = false,
    this.valueColor = AppTheme.slate900,
  });

  final String label;
  final String value;
  final bool alignEnd;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: AppTheme.slate500,
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: .4,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(color: valueColor, fontWeight: FontWeight.w900),
        ),
      ],
    );
  }
}

class _ProductSearchResults extends StatelessWidget {
  const _ProductSearchResults({
    required this.products,
    required this.selectedProduct,
    required this.onSelected,
  });

  final List<Product> products;
  final Product? selectedProduct;
  final ValueChanged<Product> onSelected;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) {
      return const Text(
        'No active products match your search.',
        style: TextStyle(
          color: AppTheme.slate500,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      );
    }

    return Container(
      constraints: const BoxConstraints(maxHeight: 140),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        itemCount: products.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final product = products[index];
          final selected = product.id == selectedProduct?.id;
          return ListTile(
            dense: true,
            selected: selected,
            selectedTileColor: const Color(0xFFEFF6FF),
            title: Text(
              product.name,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            subtitle: Text(
              '${product.categoryName} · ${product.barcode ?? '-'} · ${product.quantity} available',
            ),
            trailing: Text(
              _formatMoney(product.sellingPriceMinor),
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            onTap: () => onSelected(product),
          );
        },
      ),
    );
  }
}

class _ProductPreview extends StatelessWidget {
  const _ProductPreview({required this.product});

  final Product? product;

  @override
  Widget build(BuildContext context) {
    final selectedProduct = product;
    if (selectedProduct == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.slate200),
        ),
        child: const Row(
          children: [
            Icon(Icons.inventory_2_outlined, color: AppTheme.slate500),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Select an active product to show stock, barcode, and default price.',
                style: TextStyle(
                  color: AppTheme.slate500,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Row(
        children: [
          const Icon(Icons.inventory_2_outlined, color: AppTheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '${selectedProduct.name} · ${selectedProduct.categoryName} · ${selectedProduct.barcode ?? '-'} · Available: ${selectedProduct.quantity} · Default: ${_formatMoney(selectedProduct.sellingPriceMinor)}',
              style: const TextStyle(
                color: AppTheme.slate900,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadonlyField extends StatelessWidget {
  const _ReadonlyField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: const TextStyle(
              color: AppTheme.slate500,
              fontWeight: FontWeight.w800,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppTheme.slate900,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalStrip extends StatelessWidget {
  const _TotalStrip({required this.total});

  final String total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.slate900,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Total Amount',
              style: TextStyle(
                color: AppTheme.slate500,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            total,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _HintBox extends StatelessWidget {
  const _HintBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Text(
        message,
        style: const TextStyle(
          color: Color(0xFFB45309),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DialogActions extends StatelessWidget {
  const _DialogActions({
    required this.primaryLabel,
    required this.onPrimary,
    this.primaryTone = AppButtonTone.primary,
  });

  final String primaryLabel;
  final VoidCallback? onPrimary;
  final AppButtonTone primaryTone;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: AppButton(
            label: 'Cancel',
            tone: AppButtonTone.secondary,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: AppButton(
            label: primaryLabel,
            tone: primaryTone,
            onPressed: onPrimary,
          ),
        ),
      ],
    );
  }
}

class _CustomerRow {
  const _CustomerRow({
    required this.databaseId,
    required this.id,
    required this.name,
    required this.initials,
    required this.phone,
    required this.totalDebt,
    required this.totalPaid,
    required this.salesCount,
    required this.lastSale,
    required this.isActive,
    required this.note,
    required this.color,
    required this.foreground,
  });

  factory _CustomerRow.fromListItem(CustomerListItem item) {
    final customer = item.customer;
    final colors = _avatarColors(customer.id);
    return _CustomerRow(
      databaseId: customer.id,
      id: _formatCustomerId(customer.id),
      name: customer.name,
      initials: _initialsForName(customer.name),
      phone: customer.phone,
      totalDebt: item.outstandingDebt,
      totalPaid: item.totalPaid,
      salesCount: item.salesCount,
      lastSale: item.lastSaleAtMs == null
          ? 'None'
          : _formatDate(item.lastSaleAtMs!),
      isActive: customer.isActive,
      note: customer.note ?? 'No internal note.',
      color: colors.$1,
      foreground: colors.$2,
    );
  }

  final int databaseId;
  final String id;
  final String name;
  final String initials;
  final String? phone;
  final int totalDebt;
  final int totalPaid;
  final int salesCount;
  final String lastSale;
  final bool isActive;
  final String note;
  final Color color;
  final Color foreground;
}

const _previewCustomer = _CustomerRow(
  databaseId: 1,
  id: 'CU-00124',
  name: 'Ahmed Benali',
  initials: 'AB',
  phone: '0555 12 34 56',
  totalDebt: 3500,
  totalPaid: 12000,
  salesCount: 8,
  lastSale: 'May 4, 2026',
  isActive: true,
  note: 'Regular customer, pays weekly.',
  color: Color(0xFFDBEAFE),
  foreground: AppTheme.primary,
);

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: AppTheme.slate200),
  );
}

const _metaTextStyle = TextStyle(
  color: AppTheme.slate500,
  fontSize: 10,
  fontWeight: FontWeight.w800,
);

String _formatMoney(int daUnits) => '${_formatNumber(daUnits)} DA';

int? _parseWholeNumber(String value) {
  final normalized = value.replaceAll('DA', '').replaceAll(',', '').trim();
  if (normalized.isEmpty || normalized.contains('.')) {
    return null;
  }
  final parsed = int.tryParse(normalized);
  if (parsed == null || parsed < 0) {
    return null;
  }
  return parsed;
}

String _paymentStatus({required int paidAmount, required int remainingAmount}) {
  if (remainingAmount <= 0) {
    return 'paid';
  }
  if (paidAmount > 0) {
    return 'partial';
  }
  return 'unpaid';
}

String _formatDateTimeInput(DateTime value) {
  final local = value.toLocal();
  return '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')} '
      '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

DateTime? _parseDateTimeInput(String value) {
  final trimmed = value.trim();
  final match = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2})$',
  ).firstMatch(trimmed);
  if (match == null) {
    return null;
  }
  final year = int.tryParse(match.group(1)!);
  final month = int.tryParse(match.group(2)!);
  final day = int.tryParse(match.group(3)!);
  final hour = int.tryParse(match.group(4)!);
  final minute = int.tryParse(match.group(5)!);
  if ([year, month, day, hour, minute].contains(null)) {
    return null;
  }
  final parsed = DateTime(year!, month!, day!, hour!, minute!);
  if (parsed.year != year ||
      parsed.month != month ||
      parsed.day != day ||
      parsed.hour != hour ||
      parsed.minute != minute) {
    return null;
  }
  return parsed;
}

String _formatNumber(int value) {
  final text = value.toString();
  final buffer = StringBuffer();
  for (var index = 0; index < text.length; index++) {
    final remaining = text.length - index;
    buffer.write(text[index]);
    if (remaining > 1 && remaining % 3 == 1) {
      buffer.write(',');
    }
  }
  return buffer.toString();
}

void _showMockMessage(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Customer logic is not implemented yet.')),
  );
}

void _showPaymentLaterMessage(BuildContext context) {
  final messenger = ScaffoldMessenger.of(context)..removeCurrentSnackBar();
  messenger.showSnackBar(
    const SnackBar(
      content: Text('Customer payments will be implemented in a later phase.'),
    ),
  );
}

void _showCustomerSaleLaterMessage(BuildContext context) {
  final messenger = ScaffoldMessenger.of(context)..removeCurrentSnackBar();
  messenger.showSnackBar(
    const SnackBar(
      content: Text('Customer sales will be implemented in a later phase.'),
    ),
  );
}

void _showVoidLaterMessage(BuildContext context) {
  final messenger = ScaffoldMessenger.of(context)..removeCurrentSnackBar();
  messenger.showSnackBar(
    const SnackBar(
      content: Text('Void payment will be implemented in the payment phase.'),
    ),
  );
}

CustomerDebtStatusFilter _debtStatusFromLabel(String? label) {
  return switch (label) {
    'Has debt' => CustomerDebtStatusFilter.hasDebt,
    'No debt' => CustomerDebtStatusFilter.noDebt,
    _ => CustomerDebtStatusFilter.all,
  };
}

String _debtStatusLabel(CustomerDebtStatusFilter filter) {
  return switch (filter) {
    CustomerDebtStatusFilter.hasDebt => 'Has debt',
    CustomerDebtStatusFilter.noDebt => 'No debt',
    CustomerDebtStatusFilter.all => 'All debt',
  };
}

CustomerActiveStatusFilter _activeStatusFromLabel(String? label) {
  return switch (label) {
    'Active' => CustomerActiveStatusFilter.active,
    'Inactive' => CustomerActiveStatusFilter.inactive,
    _ => CustomerActiveStatusFilter.all,
  };
}

String _activeStatusLabel(CustomerActiveStatusFilter filter) {
  return switch (filter) {
    CustomerActiveStatusFilter.active => 'Active',
    CustomerActiveStatusFilter.inactive => 'Inactive',
    CustomerActiveStatusFilter.all => 'All status',
  };
}

String _formatCustomerId(int id) => 'CU-${id.toString().padLeft(5, '0')}';

String _initialsForName(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) {
    return 'CU';
  }
  final initials = parts.take(2).map((part) => part[0].toUpperCase()).join();
  if (initials.length == 1) {
    return '$initials$initials';
  }
  return initials.substring(0, 2);
}

(Color, Color) _avatarColors(int id) {
  const colors = [
    (Color(0xFFDBEAFE), AppTheme.primary),
    (Color(0xFFD1FAE5), Color(0xFF059669)),
    (Color(0xFFFFEDD5), Color(0xFFD97706)),
    (Color(0xFFFCE7F3), Color(0xFFDB2777)),
    (Color(0xFFF3E8FF), Color(0xFF9333EA)),
  ];
  return colors[id % colors.length];
}

String _formatDate(int utcMs) {
  final date = DateTime.fromMillisecondsSinceEpoch(
    utcMs,
    isUtc: true,
  ).toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}
