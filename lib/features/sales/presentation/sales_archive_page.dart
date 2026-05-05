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
import '../../products/domain/product_repository.dart';
import '../domain/archive_filters.dart';
import '../domain/archive_sale_row.dart' as domain;
import '../domain/archive_sale_requests.dart';
import '../domain/archive_summary.dart';
import '../domain/sale.dart';
import '../domain/sale_repository.dart';
import '../domain/sale_transaction_service.dart';
import 'cubit/archive_cubit.dart';
import 'cubit/archive_state.dart';

class SalesArchivePage extends StatefulWidget {
  const SalesArchivePage({
    this.productRepository,
    this.transactionService,
    super.key,
  });

  final ProductRepository? productRepository;
  final SaleTransactionService? transactionService;

  @override
  State<SalesArchivePage> createState() => _SalesArchivePageState();
}

class _SalesArchivePageState extends State<SalesArchivePage> {
  final _searchController = TextEditingController();
  bool _isEditMode = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ArchiveCubit, ArchiveState>(
      builder: (context, state) {
        final view = _ArchiveViewData.fromState(state);
        if (_searchController.text != view.filters.query) {
          _searchController.text = view.filters.query;
          _searchController.selection = TextSelection.collapsed(
            offset: _searchController.text.length,
          );
        }

        final rows = view.sales.map(_ArchiveSaleRow.fromDomain).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ArchiveDatePanel(
              selectedDate: view.selectedDate,
              searchController: _searchController,
              filters: view.filters,
              onOpenArchive: () => context.read<ArchiveCubit>().loadArchive(),
              onToday: () => context.read<ArchiveCubit>().loadArchive(
                selectedDate: DateTime.now(),
              ),
              onDatePicked: (date) =>
                  context.read<ArchiveCubit>().loadArchive(selectedDate: date),
              onSearchChanged: context.read<ArchiveCubit>().search,
              onStatusChanged: (status) =>
                  context.read<ArchiveCubit>().setStatusFilter(status),
            ),
            const SizedBox(height: 20),
            PageHeader(
              title: 'Sales Archive: ${_formatDate(view.selectedDate)}',
              subtitle: 'Historical data locked for integrity',
              actions: [
                _ModeBadge(isEditMode: _isEditMode),
                AppButton(
                  label: _isEditMode ? 'Exit Edit Mode' : 'Unlock Edit Mode',
                  icon: _isEditMode
                      ? Icons.lock_outline
                      : Icons.lock_open_outlined,
                  tone: AppButtonTone.secondary,
                  onPressed: _isEditMode
                      ? () => setState(() => _isEditMode = false)
                      : () async {
                          final unlocked = await _showPinDialog(context);
                          if (unlocked == true && mounted) {
                            setState(() => _isEditMode = true);
                          }
                        },
                ),
              ],
            ),
            const SizedBox(height: 24),
            _SummaryGrid(summary: view.summary, rowsCount: rows.length),
            const SizedBox(height: 18),
            _ArchiveToolbar(
              rowsCount: rows.length,
              isEditMode: _isEditMode,
              onPreviewAddSale: () async {
                final didChange = await _showAddSaleDialog(
                  context,
                  selectedDate: view.selectedDate,
                  productRepository: widget.productRepository,
                  transactionService: widget.transactionService,
                );
                if (didChange == true && context.mounted) {
                  await context.read<ArchiveCubit>().loadArchive(
                    selectedDate: view.selectedDate,
                  );
                }
              },
            ),
            const SizedBox(height: 14),
            if (state is ArchiveLoading)
              const _StateCard(
                child: AppLoadingState(message: 'Loading archive sales...'),
              )
            else if (state is ArchiveError)
              _StateCard(
                child: AppEmptyState(
                  title: 'Error loading archive sales',
                  message: state.message,
                  icon: Icons.storage_outlined,
                ),
              )
            else if (rows.isEmpty)
              const _StateCard(
                child: AppEmptyState(
                  title: 'No sales found for selected date',
                  message: 'Choose another day or clear the search.',
                  icon: Icons.search_off_outlined,
                ),
              )
            else
              _ArchiveTable(
                rows: rows,
                isEditMode: _isEditMode,
                onInfo: () => _showArchiveInfoMessage(context),
                onEdit: (row) async {
                  final didChange = await _showEditSaleDialog(
                    context,
                    row,
                    transactionService: widget.transactionService,
                  );
                  if (didChange == true && context.mounted) {
                    await context.read<ArchiveCubit>().loadArchive(
                      selectedDate: view.selectedDate,
                    );
                  }
                },
                onCancel: (row) async {
                  final didChange = await _showCancelSaleDialog(
                    context,
                    row,
                    transactionService: widget.transactionService,
                  );
                  if (didChange == true && context.mounted) {
                    await context.read<ArchiveCubit>().loadArchive(
                      selectedDate: view.selectedDate,
                    );
                  }
                },
              ),
          ],
        );
      },
    );
  }
}

class _ArchiveDatePanel extends StatelessWidget {
  const _ArchiveDatePanel({
    required this.selectedDate,
    required this.searchController,
    required this.filters,
    required this.onOpenArchive,
    required this.onToday,
    required this.onDatePicked,
    required this.onSearchChanged,
    required this.onStatusChanged,
  });

  final DateTime selectedDate;
  final TextEditingController searchController;
  final ArchiveFilters filters;
  final VoidCallback onOpenArchive;
  final VoidCallback onToday;
  final ValueChanged<DateTime> onDatePicked;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<ArchiveSaleStatusFilter> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 900;
          final dateBox = _DateBox(
            selectedDate: selectedDate,
            onDatePicked: onDatePicked,
          );
          final buttons = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppButton(
                label: 'Open Archive',
                icon: Icons.folder_open_outlined,
                onPressed: onOpenArchive,
              ),
              const SizedBox(width: 10),
              AppButton(
                label: 'Today',
                icon: Icons.today_outlined,
                tone: AppButtonTone.secondary,
                onPressed: onToday,
              ),
            ],
          );
          final search = AppTextField.search(
            hintText: 'Quick search archived sales...',
            controller: searchController,
            onChanged: onSearchChanged,
          );
          final statusFilter = SizedBox(
            width: 170,
            child: AppDropdown(
              value: _statusFilterLabel(filters.status),
              items: const ['All statuses', 'Active', 'Cancelled'],
              onChanged: (value) {
                if (value == null) {
                  return;
                }
                onStatusChanged(_statusFilterFromLabel(value));
              },
            ),
          );
          const badge = _DatabaseBadge();

          if (narrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                dateBox,
                const SizedBox(height: 12),
                search,
                const SizedBox(height: 12),
                statusFilter,
                const SizedBox(height: 12),
                buttons,
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerLeft, child: badge),
              ],
            );
          }

          return Row(
            children: [
              SizedBox(width: 220, child: dateBox),
              const SizedBox(width: 12),
              Expanded(child: search),
              const SizedBox(width: 12),
              statusFilter,
              const SizedBox(width: 12),
              buttons,
              const SizedBox(width: 12),
              badge,
            ],
          );
        },
      ),
    );
  }
}

class _DateBox extends StatelessWidget {
  const _DateBox({required this.selectedDate, required this.onDatePicked});

  final DateTime selectedDate;
  final ValueChanged<DateTime> onDatePicked;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: selectedDate,
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          onDatePicked(picked);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.slate200),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: AppTheme.slate500,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _formatDate(selectedDate),
                style: const TextStyle(
                  color: AppTheme.slate900,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DatabaseBadge extends StatelessWidget {
  const _DatabaseBadge();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFDBEAFE)),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.storage_outlined, size: 16, color: AppTheme.primary),
            SizedBox(width: 6),
            Text(
              'Local Database',
              style: TextStyle(
                color: AppTheme.primary,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeBadge extends StatelessWidget {
  const _ModeBadge({required this.isEditMode});

  final bool isEditMode;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isEditMode ? const Color(0xFFEFF6FF) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isEditMode ? const Color(0xFFBFDBFE) : AppTheme.slate200,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isEditMode ? Icons.lock_open_outlined : Icons.lock_outline,
              size: 16,
              color: isEditMode ? AppTheme.primary : AppTheme.slate500,
            ),
            const SizedBox(width: 6),
            Text(
              isEditMode ? 'EDIT MODE UNLOCKED' : 'READ-ONLY MODE',
              style: TextStyle(
                color: isEditMode ? AppTheme.primary : AppTheme.slate500,
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: .5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.summary, required this.rowsCount});

  final ArchiveSummary summary;
  final int rowsCount;

  @override
  Widget build(BuildContext context) {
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
              ? 2.0
              : columns == 2
              ? 2.35
              : 3.2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            AppSummaryCard(
              label: 'Total Revenue',
              value: _formatMoney(summary.totalRevenueMinor),
              detail: 'Selected archive date',
              icon: Icons.payments_outlined,
              accentColor: AppTheme.primary,
            ),
            AppSummaryCard(
              label: 'Sales Count',
              value: '${summary.salesCount}',
              detail: 'Showing $rowsCount records',
              icon: Icons.receipt_long_outlined,
              accentColor: Color(0xFFD97706),
            ),
            AppSummaryCard(
              label: 'Items Sold',
              value: '${summary.totalItemsSold}',
              detail: 'Stock snapshot',
              icon: Icons.shopping_basket_outlined,
              accentColor: Color(0xFF059669),
            ),
            AppSummaryCard(
              label: 'Cancelled Sales',
              value: '${summary.cancelledSalesCount}',
              detail: 'Stock restore later',
              icon: Icons.cancel_outlined,
              accentColor: AppTheme.danger,
            ),
          ],
        );
      },
    );
  }
}

class _ArchiveToolbar extends StatelessWidget {
  const _ArchiveToolbar({
    required this.rowsCount,
    required this.isEditMode,
    required this.onPreviewAddSale,
  });

  final int rowsCount;
  final bool isEditMode;
  final VoidCallback onPreviewAddSale;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Row(
              children: [
                Text(
                  'Archived Transactions',
                  style: TextStyle(
                    color: AppTheme.slate900,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          Text(
            'Showing $rowsCount records',
            style: const TextStyle(
              color: AppTheme.slate500,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 14),
          AppButton(
            label: 'Add Sale to This Date',
            icon: isEditMode ? Icons.add_circle_outline : Icons.lock_outline,
            onPressed: isEditMode ? onPreviewAddSale : null,
          ),
          const SizedBox(width: 10),
        ],
      ),
    );
  }
}

class _ArchiveTable extends StatelessWidget {
  const _ArchiveTable({
    required this.rows,
    required this.isEditMode,
    required this.onInfo,
    required this.onEdit,
    required this.onCancel,
  });

  final List<_ArchiveSaleRow> rows;
  final bool isEditMode;
  final VoidCallback onInfo;
  final ValueChanged<_ArchiveSaleRow> onEdit;
  final ValueChanged<_ArchiveSaleRow> onCancel;

  @override
  Widget build(BuildContext context) {
    return AppDataTableContainer(
      child: SizedBox(
        width: 1800,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DataTable(
              columnSpacing: 34,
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
                DataColumn(label: Text('SALE ID')),
                DataColumn(label: Text('PRODUCT')),
                DataColumn(label: Text('CATEGORY')),
                DataColumn(label: Text('BARCODE')),
                DataColumn(label: Text('QTY'), numeric: true),
                DataColumn(label: Text('UNIT PRICE'), numeric: true),
                DataColumn(label: Text('TOTAL'), numeric: true),
                DataColumn(label: Text('SOLD AT')),
                DataColumn(label: Text('CUSTOMER')),
                DataColumn(label: Text('STATUS')),
                DataColumn(label: Text('ACTIONS')),
              ],
              rows: rows.map((row) => _dataRow(context, row)).toList(),
            ),
            _PaginationFooter(rowsCount: rows.length),
          ],
        ),
      ),
    );
  }

  DataRow _dataRow(BuildContext context, _ArchiveSaleRow row) {
    final textStyle = row.isCancelled
        ? const TextStyle(
            color: AppTheme.slate500,
            decoration: TextDecoration.lineThrough,
            fontStyle: FontStyle.italic,
          )
        : null;

    return DataRow(
      color: WidgetStateProperty.resolveWith(
        (_) => row.isCancelled ? const Color(0x33F1F5F9) : Colors.white,
      ),
      cells: [
        DataCell(Text(row.saleId, style: textStyle)),
        DataCell(Text(row.product, style: textStyle)),
        DataCell(Text(row.category, style: textStyle)),
        DataCell(Text(row.barcode, style: textStyle)),
        DataCell(Text('${row.quantity}', style: textStyle)),
        DataCell(Text(_formatMoney(row.unitPrice), style: textStyle)),
        DataCell(
          Text(
            _formatMoney(row.total),
            style:
                textStyle ??
                const TextStyle(
                  color: AppTheme.slate900,
                  fontWeight: FontWeight.w900,
                ),
          ),
        ),
        DataCell(Text(row.soldAt, style: textStyle)),
        DataCell(Text(row.customer, style: textStyle)),
        DataCell(
          row.isCancelled
              ? const AppStatusBadge.cancelled()
              : const AppStatusBadge.active(),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Archive sale info',
                onPressed: onInfo,
                icon: const Icon(Icons.info_outline),
                color: AppTheme.slate500,
                iconSize: 18,
              ),
              if (isEditMode) ...[
                IconButton(
                  tooltip: 'Edit archived sale',
                  onPressed: row.isCancelled ? null : () => onEdit(row),
                  icon: const Icon(Icons.edit_outlined),
                  color: AppTheme.primary,
                  iconSize: 18,
                ),
                IconButton(
                  tooltip: 'Cancel archived sale',
                  onPressed: row.isCancelled ? null : () => onCancel(row),
                  icon: const Icon(Icons.cancel_outlined),
                  color: AppTheme.danger,
                  iconSize: 18,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _PaginationFooter extends StatelessWidget {
  const _PaginationFooter({required this.rowsCount});

  final int rowsCount;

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
              'Showing archived transactions',
              style: TextStyle(color: AppTheme.slate500, fontSize: 12),
            ),
          ),
          Text(
            '$rowsCount records',
            style: const TextStyle(color: AppTheme.slate500, fontSize: 12),
          ),
          const SizedBox(width: 12),
          OutlinedButton(onPressed: null, child: const Text('Previous')),
          const SizedBox(width: 8),
          FilledButton(onPressed: () {}, child: const Text('1')),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: null, child: const Text('Next')),
        ],
      ),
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
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: child,
    );
  }
}

Future<bool?> _showPinDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    builder: (_) => const Dialog(
      backgroundColor: Colors.transparent,
      child: AppDialogFrame(
        title: 'Enter PIN',
        width: 440,
        child: _PinUnlockDialogContent(),
      ),
    ),
  );
}

class _PinUnlockDialogContent extends StatefulWidget {
  const _PinUnlockDialogContent();

  @override
  State<_PinUnlockDialogContent> createState() =>
      _PinUnlockDialogContentState();
}

class _PinUnlockDialogContentState extends State<_PinUnlockDialogContent> {
  final _pinController = TextEditingController();
  String? _errorMessage;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  void _unlock() {
    if (_MockPinVerifier.verify(_pinController.text)) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _errorMessage = 'Wrong PIN. Please try again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Historical data modification requires security clearance.',
          style: TextStyle(
            color: AppTheme.slate500,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _pinController,
          obscureText: true,
          keyboardType: TextInputType.number,
          onSubmitted: (_) => _unlock(),
          decoration: const InputDecoration(
            labelText: 'PIN',
            hintText: 'Enter PIN',
            prefixIcon: Icon(Icons.pin_outlined),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _errorMessage ?? 'Temporary mock PIN for this phase: 1234',
          style: TextStyle(
            color: _errorMessage == null ? AppTheme.slate500 : AppTheme.danger,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Cancel',
                tone: AppButtonTone.secondary,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppButton(
                label: 'Unlock',
                icon: Icons.lock_open_outlined,
                onPressed: _unlock,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MockPinVerifier {
  const _MockPinVerifier._();

  // TODO: Replace this mock with the real Settings/PinService integration.
  static bool verify(String pin) => pin.trim() == '1234';
}

Future<bool?> _showAddSaleDialog(
  BuildContext context, {
  required DateTime selectedDate,
  required ProductRepository? productRepository,
  required SaleTransactionService? transactionService,
}) {
  return showDialog<bool>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      child: AppDialogFrame(
        title: 'Add Sale to Selected Date',
        width: 620,
        child: _AddOldSaleDialogContent(
          selectedDate: selectedDate,
          productRepository: productRepository,
          transactionService: transactionService,
        ),
      ),
    ),
  );
}

class _AddOldSaleDialogContent extends StatefulWidget {
  const _AddOldSaleDialogContent({
    required this.selectedDate,
    required this.productRepository,
    required this.transactionService,
  });

  final DateTime selectedDate;
  final ProductRepository? productRepository;
  final SaleTransactionService? transactionService;

  @override
  State<_AddOldSaleDialogContent> createState() =>
      _AddOldSaleDialogContentState();
}

class _AddOldSaleDialogContentState extends State<_AddOldSaleDialogContent> {
  final _timeController = TextEditingController(text: '14:30');
  final _quantityController = TextEditingController(text: '1');
  final _priceController = TextEditingController();
  List<Product> _products = const [];
  Product? _selectedProduct;
  String? _errorMessage;
  bool _isLoadingProducts = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    _timeController.dispose();
    _quantityController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    final repository = widget.productRepository;
    if (repository == null) {
      setState(() {
        _isLoadingProducts = false;
        _errorMessage = 'Product data is unavailable in this preview.';
      });
      return;
    }
    try {
      final products = (await repository.getProducts())
          .where((product) => product.isActive)
          .toList();
      setState(() {
        _products = products;
        _selectedProduct = products.isEmpty ? null : products.first;
        _priceController.text =
            _selectedProduct?.sellingPriceMinor.toString() ?? '';
        _isLoadingProducts = false;
      });
    } on Object {
      setState(() {
        _isLoadingProducts = false;
        _errorMessage = 'Could not load products.';
      });
    }
  }

  Future<void> _save() async {
    final service = widget.transactionService;
    if (service == null) {
      setState(
        () => _errorMessage = 'Archive transaction service unavailable.',
      );
      return;
    }
    final product = _selectedProduct;
    if (product == null) {
      setState(() => _errorMessage = 'Product is required.');
      return;
    }
    final quantity = _parsePositiveInt(_quantityController.text);
    if (quantity == null) {
      setState(() => _errorMessage = 'Quantity must be greater than 0.');
      return;
    }
    final unitPrice = _parseWholeDa(_priceController.text);
    if (unitPrice == null) {
      setState(() => _errorMessage = 'Sale price must be a whole number.');
      return;
    }
    if (unitPrice < 0) {
      setState(() => _errorMessage = 'Sale price cannot be negative.');
      return;
    }
    final soldAtMs = _selectedDateTimeMs(
      widget.selectedDate,
      _timeController.text,
    );
    if (soldAtMs == null) {
      setState(() => _errorMessage = 'Sold at time is invalid.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await service.addSaleToArchiveDate(
        AddArchiveSaleRequest(
          productId: product.id,
          quantity: quantity,
          unitPriceMinor: unitPrice,
          soldAtMs: soldAtMs,
        ),
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on SaleFailure catch (error) {
      setState(() {
        _isSaving = false;
        _errorMessage = error.message;
      });
    } on Object {
      setState(() {
        _isSaving = false;
        _errorMessage = 'Could not save archived sale.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = _selectedProduct;
    final quantity = _parsePositiveInt(_quantityController.text) ?? 0;
    final price = _parseWholeDa(_priceController.text) ?? 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ReadonlyField(
          label: 'Selected Date',
          value: _formatDate(widget.selectedDate),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _timeController,
          decoration: const InputDecoration(
            labelText: 'Sold At Time',
            hintText: '10:30',
          ),
        ),
        const SizedBox(height: 12),
        if (_isLoadingProducts)
          const AppLoadingState(message: 'Loading products...')
        else
          DropdownButtonFormField<Product>(
            initialValue: product,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Product'),
            items: _products
                .map(
                  (product) => DropdownMenuItem(
                    value: product,
                    child: Text('${product.name} · ${product.categoryName}'),
                  ),
                )
                .toList(),
            onChanged: (value) {
              setState(() {
                _selectedProduct = value;
                _priceController.text =
                    value?.sellingPriceMinor.toString() ?? '';
              });
            },
          ),
        const SizedBox(height: 12),
        _ProductPreview(
          product: product?.name ?? 'No product selected',
          category: product?.categoryName ?? '-',
          availability: product == null ? '-' : '${product.quantity} available',
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _priceController,
                decoration: const InputDecoration(
                  labelText: 'Sale Unit Price',
                  suffixText: 'DA',
                ),
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _quantityController,
                decoration: const InputDecoration(labelText: 'Quantity'),
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const _ReadonlyField(label: 'Payment Method', value: 'Cash'),
        const SizedBox(height: 12),
        _TotalStrip(total: _formatMoney(quantity * price)),
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          _ErrorText(_errorMessage!),
        ],
        const SizedBox(height: 18),
        Row(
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
                label: 'Save Sale to Archive Date',
                onPressed: _isSaving ? null : _save,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

Future<bool?> _showEditSaleDialog(
  BuildContext context,
  _ArchiveSaleRow row, {
  required SaleTransactionService? transactionService,
}) {
  return showDialog<bool>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      child: AppDialogFrame(
        title: 'Edit Archived Sale',
        width: 560,
        child: _EditArchivedSaleDialogContent(
          row: row,
          transactionService: transactionService,
        ),
      ),
    ),
  );
}

class _EditArchivedSaleDialogContent extends StatefulWidget {
  const _EditArchivedSaleDialogContent({
    required this.row,
    required this.transactionService,
  });

  final _ArchiveSaleRow row;
  final SaleTransactionService? transactionService;

  @override
  State<_EditArchivedSaleDialogContent> createState() =>
      _EditArchivedSaleDialogContentState();
}

class _EditArchivedSaleDialogContentState
    extends State<_EditArchivedSaleDialogContent> {
  late final TextEditingController _quantityController;
  late final TextEditingController _unitPriceController;
  String? _errorMessage;
  bool _isSaving = false;

  _ArchiveSaleRow get row => widget.row;

  @override
  void initState() {
    super.initState();
    _quantityController = TextEditingController(text: '${row.quantity}');
    _unitPriceController = TextEditingController(text: '${row.unitPrice}');
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _unitPriceController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final service = widget.transactionService;
    if (service == null) {
      setState(
        () => _errorMessage = 'Archive transaction service unavailable.',
      );
      return;
    }
    final quantity = _parsePositiveInt(_quantityController.text);
    if (quantity == null) {
      setState(() => _errorMessage = 'Quantity must be greater than 0.');
      return;
    }
    final unitPrice = _parseWholeDa(_unitPriceController.text);
    if (unitPrice == null) {
      setState(() => _errorMessage = 'Sale price must be a whole number.');
      return;
    }
    if (unitPrice < 0) {
      setState(() => _errorMessage = 'Sale price cannot be negative.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await service.editArchivedSale(
        EditArchivedSaleRequest(
          saleId: row.saleIdValue,
          quantity: quantity,
          unitPriceMinor: unitPrice,
        ),
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on SaleFailure catch (error) {
      setState(() {
        _isSaving = false;
        _errorMessage = error.message;
      });
    } on Object {
      setState(() {
        _isSaving = false;
        _errorMessage = 'Could not edit archived sale.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final quantity = _parsePositiveInt(_quantityController.text) ?? 0;
    final unitPrice = _parseWholeDa(_unitPriceController.text) ?? 0;
    final quantityDifference = quantity - row.quantity;
    final stockHint = quantityDifference > 0
        ? 'Stock will decrease by $quantityDifference.'
        : quantityDifference < 0
        ? 'Stock will increase by ${-quantityDifference}.'
        : 'Stock will increase by 0 (No change).';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ReadonlyField(label: 'Sale ID', value: row.saleId),
        const SizedBox(height: 12),
        _ProductPreview(product: row.product, category: row.category),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(labelText: 'Quantity'),
                controller: _quantityController,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  labelText: 'Unit Price',
                  suffixText: 'DA',
                ),
                controller: _unitPriceController,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _ReadonlyField(label: 'Archived Total', value: _formatMoney(row.total)),
        const SizedBox(height: 12),
        _TotalStrip(total: _formatMoney(quantity * unitPrice)),
        const SizedBox(height: 12),
        _HintBox(message: stockHint),
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          _ErrorText(_errorMessage!),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Discard',
                tone: AppButtonTone.secondary,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppButton(
                label: 'Save Changes',
                onPressed: _isSaving ? null : _save,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

Future<bool?> _showCancelSaleDialog(
  BuildContext context,
  _ArchiveSaleRow row, {
  required SaleTransactionService? transactionService,
}) {
  return showDialog<bool>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      child: AppDialogFrame(
        title: 'Cancel Archived Sale',
        width: 460,
        child: _CancelArchivedSaleDialogContent(
          row: row,
          transactionService: transactionService,
        ),
      ),
    ),
  );
}

class _CancelArchivedSaleDialogContent extends StatefulWidget {
  const _CancelArchivedSaleDialogContent({
    required this.row,
    required this.transactionService,
  });

  final _ArchiveSaleRow row;
  final SaleTransactionService? transactionService;

  @override
  State<_CancelArchivedSaleDialogContent> createState() =>
      _CancelArchivedSaleDialogContentState();
}

class _CancelArchivedSaleDialogContentState
    extends State<_CancelArchivedSaleDialogContent> {
  final _reasonController = TextEditingController();
  String? _errorMessage;
  bool _isSaving = false;

  _ArchiveSaleRow get row => widget.row;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _cancelSale() async {
    final service = widget.transactionService;
    if (service == null) {
      setState(
        () => _errorMessage = 'Archive transaction service unavailable.',
      );
      return;
    }
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      setState(() => _errorMessage = 'Cancel reason is required.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await service.cancelArchivedSale(
        CancelArchivedSaleRequest(saleId: row.saleIdValue, reason: reason),
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on SaleFailure catch (error) {
      setState(() {
        _isSaving = false;
        _errorMessage = error.message;
      });
    } on Object {
      setState(() {
        _isSaving = false;
        _errorMessage = 'Could not cancel archived sale.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.warning_amber_outlined,
          size: 52,
          color: AppTheme.danger,
        ),
        const SizedBox(height: 16),
        Text(
          'Cancelling ${row.saleId} will restore ${row.quantity} ${row.product} back to stock and mark the sale cancelled, not deleted.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppTheme.slate700,
            fontWeight: FontWeight.w600,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 14),
        const _PinRequiredBadge(),
        const SizedBox(height: 14),
        TextField(
          controller: _reasonController,
          minLines: 3,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Reason for cancellation',
            hintText: 'e.g. Wrong archived quantity',
          ),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          _ErrorText(_errorMessage!),
        ],
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Keep Sale',
                tone: AppButtonTone.secondary,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppButton(
                label: 'Confirm Cancellation',
                tone: AppButtonTone.danger,
                onPressed: _isSaving ? null : _cancelSale,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ProductPreview extends StatelessWidget {
  const _ProductPreview({
    this.product = 'Milk Pack',
    this.category = 'Dairy',
    this.availability = '8 available',
  });

  final String product;
  final String category;
  final String availability;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFDBEAFE)),
      ),
      child: Row(
        children: [
          const Icon(Icons.inventory_2_outlined, color: AppTheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '$product · $category · $availability',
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

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Text(
      message,
      style: const TextStyle(
        color: AppTheme.danger,
        fontSize: 12,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _PinRequiredBadge extends StatelessWidget {
  const _PinRequiredBadge();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_outline, size: 15, color: Color(0xFFB45309)),
            SizedBox(width: 6),
            Text(
              'Edit mode required',
              style: TextStyle(
                color: Color(0xFFB45309),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class _ArchiveSaleRow {
  const _ArchiveSaleRow({
    required this.saleIdValue,
    required this.saleId,
    required this.product,
    required this.category,
    required this.barcode,
    required this.quantity,
    required this.unitPrice,
    required this.total,
    required this.soldAt,
    required this.customer,
    required this.isCancelled,
  });

  factory _ArchiveSaleRow.fromDomain(domain.ArchiveSaleRow row) {
    return _ArchiveSaleRow(
      saleId: 'S-${row.saleId}',
      saleIdValue: row.saleId,
      product: row.productNameSnapshot,
      category: row.categoryNameSnapshot,
      barcode: row.barcode == null || row.barcode!.trim().isEmpty
          ? '-'
          : row.barcode!,
      quantity: row.quantitySold,
      unitPrice: row.unitPriceSnapshotMinor,
      total: row.totalAmountMinor,
      soldAt: _formatTime(row.soldAtMs),
      customer: row.customerDisplayName,
      isCancelled: row.status == SaleStatus.cancelled,
    );
  }



  final int saleIdValue;  
  final String saleId;
  final String product;
  final String category;
  final String barcode;
  final int quantity;
  final int unitPrice;
  final int total;
  final String soldAt;
  final String customer;
  final bool isCancelled;
}

class _ArchiveViewData {
  const _ArchiveViewData({
    required this.selectedDate,
    required this.filters,
    required this.sales,
    required this.summary,
  });

  factory _ArchiveViewData.fromState(ArchiveState state) {
    return switch (state) {
      ArchiveLoading(:final selectedDate, :final filters) => _ArchiveViewData(
        selectedDate: selectedDate,
        filters: filters,
        sales: const [],
        summary: _emptySummary,
      ),
      ArchiveLoaded(
        :final selectedDate,
        :final filters,
        :final sales,
        :final summary,
      ) =>
        _ArchiveViewData(
          selectedDate: selectedDate,
          filters: filters,
          sales: sales,
          summary: summary,
        ),
      ArchiveError(
        :final selectedDate,
        :final filters,
        :final sales,
        :final summary,
      ) =>
        _ArchiveViewData(
          selectedDate: selectedDate,
          filters: filters,
          sales: sales,
          summary: summary ?? _emptySummary,
        ),
      ArchiveInitial() => _ArchiveViewData(
        selectedDate: DateTime.now(),
        filters: const ArchiveFilters(),
        sales: const [],
        summary: _emptySummary,
      ),
    };
  }

  final DateTime selectedDate;
  final ArchiveFilters filters;
  final List<domain.ArchiveSaleRow> sales;
  final ArchiveSummary summary;
}

const _emptySummary = ArchiveSummary(
  totalRevenueMinor: 0,
  salesCount: 0,
  totalItemsSold: 0,
  cancelledSalesCount: 0,
);

String _statusFilterLabel(ArchiveSaleStatusFilter status) {
  return switch (status) {
    ArchiveSaleStatusFilter.all => 'All statuses',
    ArchiveSaleStatusFilter.active => 'Active',
    ArchiveSaleStatusFilter.cancelled => 'Cancelled',
  };
}

ArchiveSaleStatusFilter _statusFilterFromLabel(String label) {
  return switch (label) {
    'Active' => ArchiveSaleStatusFilter.active,
    'Cancelled' => ArchiveSaleStatusFilter.cancelled,
    _ => ArchiveSaleStatusFilter.all,
  };
}

String _formatDate(DateTime date) {
  final local = date.toLocal();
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
  return '${months[local.month - 1]} ${local.day}, ${local.year}';
}

String _formatTime(int utcMs) {
  final local = DateTime.fromMillisecondsSinceEpoch(
    utcMs,
    isUtc: true,
  ).toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

int? _selectedDateTimeMs(DateTime selectedDate, String timeText) {
  final parts = timeText.trim().split(':');
  if (parts.length != 2) {
    return null;
  }
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) {
    return null;
  }
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
    return null;
  }
  final localDate = selectedDate.toLocal();
  return DateTime(
    localDate.year,
    localDate.month,
    localDate.day,
    hour,
    minute,
  ).toUtc().millisecondsSinceEpoch;
}

int? _parsePositiveInt(String value) {
  final parsed = int.tryParse(value.trim());
  if (parsed == null || parsed <= 0) {
    return null;
  }
  return parsed;
}

int? _parseWholeDa(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty || trimmed.contains('.')) {
    return null;
  }
  return int.tryParse(trimmed);
}

String _formatMoney(int daUnits) => '${_formatNumber(daUnits)} DA';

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

void _showArchiveInfoMessage(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Archive sale details view is not implemented yet.')),
  );
}
