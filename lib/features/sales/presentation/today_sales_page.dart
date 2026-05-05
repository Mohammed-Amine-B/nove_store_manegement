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
import '../domain/create_sale_request.dart';
import '../domain/sale.dart';
import '../domain/today_sales_summary.dart';
import 'cubit/sale_cubit.dart';
import 'cubit/sale_state.dart';

class TodaySalesPage extends StatefulWidget {
  const TodaySalesPage({required this.productRepository, super.key});

  final ProductRepository productRepository;

  @override
  State<TodaySalesPage> createState() => _TodaySalesPageState();
}

class _TodaySalesPageState extends State<TodaySalesPage> {
  final _searchController = TextEditingController();
  String _statusFilter = 'Status: All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SaleCubit, SaleState>(
      listener: (context, state) {
        if (state case SaleLoaded(
          message: final message?,
        ) when message.isNotEmpty) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
        }
      },
      builder: (context, state) {
        final sales = _salesFromState(state);
        final summary = switch (state) {
          SaleLoaded(:final summary) => summary,
          SaleError(:final summary?) => summary,
          _ => null,
        };
        final visibleSales = _filteredSales(sales);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PageHeader(
              title: 'Today Sales',
              subtitle: 'Daily sales overview and quick product selling',
              actions: [
                AppButton(
                  label: 'Refresh',
                  icon: Icons.refresh,
                  tone: AppButtonTone.secondary,
                  onPressed: () => context.read<SaleCubit>().loadTodaySales(),
                ),
                AppButton(
                  label: 'Sell Product',
                  icon: Icons.add_circle,
                  onPressed: () => _openSellDialog(context),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _SummaryGrid(summary: summary),
            const SizedBox(height: 16),
            if (state is SaleLoading)
              const _StateCard(
                child: AppLoadingState(message: 'Loading today sales...'),
              )
            else if (state is SaleError && state.sales.isEmpty)
              _StateCard(
                child: AppEmptyState(
                  title: 'Could not load today sales',
                  message: state.message,
                  icon: Icons.storage_outlined,
                ),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final useSidePanel = constraints.maxWidth >= 980;
                  final table = _SalesTableSection(
                    sales: visibleSales,
                    searchController: _searchController,
                    statusFilter: _statusFilter,
                    onSearchChanged: (_) => setState(() {}),
                    onStatusFilterChanged: (value) {
                      setState(() => _statusFilter = value ?? 'Status: All');
                    },
                    onResetFilters: () {
                      setState(() {
                        _searchController.clear();
                        _statusFilter = 'Status: All';
                      });
                    },
                  );
                  const sidePanel = _RightInfoPanel();

                  if (!useSidePanel) {
                    return Column(
                      children: [table, const SizedBox(height: 16), sidePanel],
                    );
                  }

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: table),
                      const SizedBox(width: 16),
                      const SizedBox(width: 320, child: sidePanel),
                    ],
                  );
                },
              ),
          ],
        );
      },
    );
  }

  List<Sale> _salesFromState(SaleState state) {
    return switch (state) {
      SaleLoaded(:final sales) => sales,
      SaleError(:final sales) => sales,
      _ => const <Sale>[],
    };
  }

  List<Sale> _filteredSales(List<Sale> sales) {
    final query = _searchController.text.trim().toLowerCase();
    return sales.where((sale) {
      final statusMatches = switch (_statusFilter) {
        'Active' => sale.status == SaleStatus.active,
        'Cancelled' => sale.status == SaleStatus.cancelled,
        _ => true,
      };
      if (!statusMatches) {
        return false;
      }
      if (query.isEmpty) {
        return true;
      }
      final item = sale.item;
      return sale.id.toString().contains(query) ||
          item.productNameSnapshot.toLowerCase().contains(query) ||
          item.categoryNameSnapshot.toLowerCase().contains(query) ||
          (item.productBarcode?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  Future<void> _openSellDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: context.read<SaleCubit>(),
        child: SellProductDialog(productRepository: widget.productRepository),
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.summary});

  final TodaySalesSummary? summary;

  @override
  Widget build(BuildContext context) {
    final totalRevenue = summary?.totalRevenueMinor ?? 0;
    final salesCount = summary?.salesCount ?? 0;
    final totalItems = summary?.totalItemsSold ?? 0;
    final cancelledCount = summary?.cancelledSalesCount ?? 0;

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
              ? 2.3
              : 3.2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            AppSummaryCard(
              label: 'Total Revenue Today',
              value: _formatMoney(totalRevenue),
              detail: 'Active cash sales',
              icon: Icons.payments_outlined,
              accentColor: AppTheme.primary,
            ),
            AppSummaryCard(
              label: 'Sales Count Today',
              value: '$salesCount',
              detail: 'Transaction records',
              icon: Icons.receipt_long_outlined,
              accentColor: const Color(0xFFD97706),
            ),
            AppSummaryCard(
              label: 'Items Sold Today',
              value: '$totalItems',
              detail: 'Units sold',
              icon: Icons.shopping_basket_outlined,
              accentColor: const Color(0xFF059669),
            ),
            AppSummaryCard(
              label: 'Cancelled Sales',
              value: '$cancelledCount',
              detail: 'Cancel flow comes later',
              icon: Icons.cancel_outlined,
              accentColor: AppTheme.danger,
            ),
          ],
        );
      },
    );
  }
}

class _SalesTableSection extends StatelessWidget {
  const _SalesTableSection({
    required this.sales,
    required this.searchController,
    required this.statusFilter,
    required this.onSearchChanged,
    required this.onStatusFilterChanged,
    required this.onResetFilters,
  });

  final List<Sale> sales;
  final TextEditingController searchController;
  final String statusFilter;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String?> onStatusFilterChanged;
  final VoidCallback onResetFilters;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.slate200),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 720;
              final search = AppTextField.search(
                controller: searchController,
                onChanged: onSearchChanged,
                hintText: 'Search by product name, barcode, or sale ID...',
              );
              final status = AppDropdown(
                value: statusFilter,
                items: const ['Status: All', 'Active', 'Cancelled'],
                onChanged: onStatusFilterChanged,
              );
              const time = AppDropdown(
                value: 'All Time',
                items: ['All Time'],
                onChanged: null,
              );
              final reset = TextButton(
                onPressed: onResetFilters,
                child: const Text(
                  'Reset Filters',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              );

              if (isNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    search,
                    const SizedBox(height: 12),
                    status,
                    const SizedBox(height: 12),
                    time,
                    const SizedBox(height: 12),
                    Align(alignment: Alignment.centerLeft, child: reset),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: search),
                  const SizedBox(width: 12),
                  SizedBox(width: 170, child: status),
                  const SizedBox(width: 12),
                  const SizedBox(width: 150, child: time),
                  const SizedBox(width: 12),
                  reset,
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        if (sales.isEmpty)
          const _StateCard(
            child: AppEmptyState(
              title: 'No sales found',
              message: 'Sell a product or clear the filters.',
            ),
          )
        else
          AppDataTableContainer(
            child: DataTable(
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
                DataColumn(label: Text('BARCODE')),
                DataColumn(label: Text('QTY')),
                DataColumn(label: Text('UNIT'), numeric: true),
                DataColumn(label: Text('TOTAL'), numeric: true),
                DataColumn(label: Text('TIME')),
                DataColumn(label: Text('STATUS')),
                DataColumn(label: Text('ACTIONS')),
              ],
              rows: sales.map((sale) => _dataRow(context, sale)).toList(),
            ),
          ),
      ],
    );
  }

  DataRow _dataRow(BuildContext context, Sale sale) {
    final isCancelled = sale.status == SaleStatus.cancelled;
    final textStyle = isCancelled
        ? const TextStyle(
            color: AppTheme.slate500,
            decoration: TextDecoration.lineThrough,
            fontStyle: FontStyle.italic,
          )
        : null;
    final item = sale.item;

    return DataRow(
      color: WidgetStateProperty.resolveWith(
        (_) => isCancelled ? const Color(0x33F1F5F9) : Colors.white,
      ),
      cells: [
        DataCell(Text('S-${sale.id}', style: textStyle)),
        DataCell(
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.productNameSnapshot,
                style:
                    textStyle ??
                    const TextStyle(
                      color: AppTheme.slate900,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                item.categoryNameSnapshot,
                style: const TextStyle(color: AppTheme.slate500, fontSize: 11),
              ),
            ],
          ),
        ),
        DataCell(Text(item.productBarcode ?? '-', style: textStyle)),
        DataCell(Text('${item.quantitySold}', style: textStyle)),
        DataCell(
          Text(_formatMoney(item.unitPriceSnapshotMinor), style: textStyle),
        ),
        DataCell(
          Text(
            _formatMoney(item.totalAmountMinor),
            style:
                textStyle ??
                const TextStyle(
                  color: AppTheme.slate900,
                  fontWeight: FontWeight.w900,
                ),
          ),
        ),
        DataCell(
          Text(
            _formatTime(sale.soldAtMs),
            style: const TextStyle(color: AppTheme.slate500),
          ),
        ),
        DataCell(
          isCancelled
              ? const AppStatusBadge.cancelled()
              : const AppStatusBadge.active(),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: () => _showMockMessage(
                  context,
                  'Sale details will be implemented later.',
                ),
                icon: const Icon(Icons.visibility_outlined),
                iconSize: 18,
                color: AppTheme.slate500,
                tooltip: 'Details',
              ),
              if (!isCancelled)
                IconButton(
                  onPressed: () => _showMockMessage(
                    context,
                    'Cancel sale will be implemented in the archive/cancel phase.',
                  ),
                  icon: const Icon(Icons.cancel_outlined),
                  iconSize: 18,
                  color: AppTheme.danger,
                  tooltip: 'Cancel sale',
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class SellProductDialog extends StatefulWidget {
  const SellProductDialog({required this.productRepository, super.key});

  final ProductRepository productRepository;

  @override
  State<SellProductDialog> createState() => _SellProductDialogState();
}

class _SellProductDialogState extends State<SellProductDialog> {
  final _searchController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _unitPriceController = TextEditingController();
  Future<List<Product>>? _productsFuture;
  List<Product> _products = const [];
  Product? _selectedProduct;
  String? _errorMessage;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _productsFuture = _loadProducts();
    _quantityController.addListener(_refreshTotal);
    _unitPriceController.addListener(_refreshTotal);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _quantityController.dispose();
    _unitPriceController.dispose();
    super.dispose();
  }

  Future<List<Product>> _loadProducts() async {
    final products = await widget.productRepository.getProducts(
      filters: const ProductFilters(
        activeStatus: ProductActiveStatusFilter.active,
      ),
    );
    _products = products;
    return products;
  }

  void _refreshTotal() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: AppDialogFrame(
        title: 'Sell New Product',
        width: 620,
        child: FutureBuilder<List<Product>>(
          future: _productsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const AppLoadingState(message: 'Loading products...');
            }
            if (snapshot.hasError) {
              return const AppEmptyState(
                title: 'Could not load products',
                message: 'Please close this dialog and try again.',
              );
            }

            final products = snapshot.data ?? const <Product>[];
            final visibleProducts = _visibleProducts(products);
            final dropdownProducts = _dropdownProducts(visibleProducts);
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField.search(
                  controller: _searchController,
                  hintText: 'Search product by name or barcode...',
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _selectedProduct?.id,
                  items: dropdownProducts
                      .map(
                        (product) => DropdownMenuItem(
                          value: product.id,
                          child: Text(
                            '${product.name} (${product.quantity} available)',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (productId) {
                    final selected = _products.firstWhere(
                      (product) => product.id == productId,
                    );
                    setState(() {
                      _selectedProduct = selected;
                      _unitPriceController.text = selected.sellingPriceMinor
                          .toString();
                      _errorMessage = null;
                    });
                  },
                  decoration: const InputDecoration(
                    labelText: 'Selected Product',
                    hintText: 'Choose a product',
                  ),
                ),
                const SizedBox(height: 16),
                _SelectedProductCard(product: _selectedProduct),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final narrow = constraints.maxWidth < 520;
                    final quantity = _QuantityControl(
                      controller: _quantityController,
                      onDecrease: _decreaseQuantity,
                      onIncrease: _increaseQuantity,
                    );
                    final prices = _PriceFields(
                      product: _selectedProduct,
                      unitPriceController: _unitPriceController,
                    );
                    if (narrow) {
                      return Column(
                        children: [
                          quantity,
                          const SizedBox(height: 14),
                          prices,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: quantity),
                        const SizedBox(width: 16),
                        Expanded(child: prices),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                const Row(
                  children: [
                    Expanded(
                      child: _ReadonlyLine(label: 'Sold At', value: 'Now'),
                    ),
                    Expanded(
                      child: _ReadonlyLine(
                        label: 'Payment Method',
                        value: 'Cash',
                        alignEnd: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.slate900,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Grand Total',
                          style: TextStyle(
                            color: AppTheme.slate500,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        _formatMoney(_totalAmountMinor),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  _WarningMessage(message: _errorMessage!),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Cancel',
                        tone: AppButtonTone.secondary,
                        onPressed: _isSaving
                            ? null
                            : () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: AppButton(
                        label: _isSaving ? 'Saving...' : 'Confirm Sale',
                        icon: Icons.check_circle_outline,
                        onPressed: _isSaving ? null : _confirmSale,
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Product> _visibleProducts(List<Product> products) {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) {
      return products;
    }
    return products.where((product) {
      return product.name.toLowerCase().contains(query) ||
          (product.barcode?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  List<Product> _dropdownProducts(List<Product> visibleProducts) {
    final selected = _selectedProduct;
    if (selected == null ||
        visibleProducts.any((product) => product.id == selected.id)) {
      return visibleProducts;
    }
    return [selected, ...visibleProducts];
  }

  int get _quantity => int.tryParse(_quantityController.text.trim()) ?? 0;

  int get _unitPriceMinor =>
      int.tryParse(_unitPriceController.text.trim()) ?? -1;

  int get _totalAmountMinor {
    if (_quantity <= 0 || _unitPriceMinor < 0) {
      return 0;
    }
    return _quantity * _unitPriceMinor;
  }

  void _decreaseQuantity() {
    final next = (_quantity <= 1 ? 1 : _quantity - 1).toString();
    _quantityController.text = next;
  }

  void _increaseQuantity() {
    final product = _selectedProduct;
    final max = product?.quantity;
    final current = _quantity <= 0 ? 0 : _quantity;
    final next = max == null ? current + 1 : (current + 1).clamp(1, max);
    _quantityController.text = '$next';
  }

  Future<void> _confirmSale() async {
    final product = _selectedProduct;
    final validationError = _validationError(product);
    if (validationError != null) {
      setState(() => _errorMessage = validationError);
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final cubit = context.read<SaleCubit>();
    await cubit.createNormalSale(
      CreateSaleRequest(
        productId: product!.id,
        quantity: _quantity,
        unitPriceMinor: _unitPriceMinor,
      ),
    );

    if (!mounted) {
      return;
    }

    final state = cubit.state;
    if (state is SaleError) {
      setState(() {
        _isSaving = false;
        _errorMessage = state.message;
        _productsFuture = _loadProducts();
      });
      return;
    }

    Navigator.of(context).pop();
  }

  String? _validationError(Product? product) {
    if (product == null) {
      return 'Product is required.';
    }
    if (!product.isActive) {
      return 'Product is inactive.';
    }
    if (_quantity <= 0) {
      return 'Quantity must be greater than 0.';
    }
    if (_quantity > product.quantity) {
      return 'Quantity cannot exceed available stock.';
    }
    if (_unitPriceMinor < 0) {
      return 'Unit price must be 0 or greater.';
    }
    return null;
  }
}

class _SelectedProductCard extends StatelessWidget {
  const _SelectedProductCard({required this.product});

  final Product? product;

  @override
  Widget build(BuildContext context) {
    final selected = product;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDBEAFE)),
      ),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              color: AppTheme.primary,
              size: 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: selected == null
                ? const Text(
                    'Choose a product to see stock and pricing.',
                    style: TextStyle(
                      color: AppTheme.slate500,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selected.name,
                        style: const TextStyle(
                          color: AppTheme.slate900,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          AppStatusBadge(
                            label: '${selected.quantity} Available',
                            backgroundColor: const Color(0xFFD1FAE5),
                            foregroundColor: const Color(0xFF047857),
                          ),
                          Text(
                            selected.categoryName,
                            style: const TextStyle(
                              color: AppTheme.slate500,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _QuantityControl extends StatelessWidget {
  const _QuantityControl({
    required this.controller,
    required this.onDecrease,
    required this.onIncrease,
  });

  final TextEditingController controller;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel('Quantity'),
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: Row(
            children: [
              _StepButton(icon: Icons.remove, onPressed: onDecrease),
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                  decoration: const InputDecoration(
                    contentPadding: EdgeInsets.symmetric(vertical: 11),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.zero,
                      borderSide: BorderSide(color: AppTheme.slate200),
                    ),
                  ),
                ),
              ),
              _StepButton(icon: Icons.add, onPressed: onIncrease),
            ],
          ),
        ),
      ],
    );
  }
}

class _PriceFields extends StatelessWidget {
  const _PriceFields({
    required this.product,
    required this.unitPriceController,
  });

  final Product? product;
  final TextEditingController unitPriceController;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel('Default Selling Price'),
        const SizedBox(height: 8),
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            product == null ? '-' : _formatMoney(product!.sellingPriceMinor),
            style: const TextStyle(
              color: AppTheme.slate500,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 12),
        const _FieldLabel('Unit Price Override'),
        const SizedBox(height: 8),
        TextField(
          controller: unitPriceController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: '0', suffixText: 'DA'),
        ),
      ],
    );
  }
}

class _ReadonlyLine extends StatelessWidget {
  const _ReadonlyLine({
    required this.label,
    required this.value,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        _FieldLabel(label),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: AppTheme.slate900,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label.toUpperCase(),
      style: const TextStyle(
        color: AppTheme.slate500,
        fontSize: 11,
        fontWeight: FontWeight.w900,
        letterSpacing: .4,
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 42,
      height: 44,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          side: const BorderSide(color: AppTheme.slate200),
          padding: EdgeInsets.zero,
        ),
        child: Icon(icon, size: 18),
      ),
    );
  }
}

class _WarningMessage extends StatelessWidget {
  const _WarningMessage({required this.message});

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
      child: Row(
        children: [
          const Icon(Icons.warning_amber, color: Color(0xFFD97706), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Color(0xFFB45309),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RightInfoPanel extends StatelessWidget {
  const _RightInfoPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, color: AppTheme.primary),
              SizedBox(width: 8),
              Text(
                'Selling Mode',
                style: TextStyle(
                  color: AppTheme.slate900,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          SizedBox(height: 18),
          _InfoLine(label: 'Method', value: 'Cash only'),
          _InfoLine(label: 'Type', value: 'One prod + qty'),
          _InfoLine(label: 'Override', value: 'Enabled', positive: true),
          _InfoLine(label: 'Stock Check', value: 'Enabled', positive: true),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.label,
    required this.value,
    this.positive = false,
  });

  final String label;
  final String value;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: AppTheme.slate500, fontSize: 14),
            ),
          ),
          if (positive) ...[
            const Icon(Icons.check_circle, color: Color(0xFF059669), size: 16),
            const SizedBox(width: 6),
          ],
          Text(
            value,
            style: TextStyle(
              color: positive ? const Color(0xFF059669) : AppTheme.slate900,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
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
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: child,
    );
  }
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

String _formatTime(int ms) {
  final value = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

void _showMockMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
