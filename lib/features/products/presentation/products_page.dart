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
import '../../categories/domain/category.dart';
import '../../categories/domain/category_repository.dart';
import '../domain/product.dart';
import '../domain/product_filters.dart';
import 'cubit/product_cubit.dart';
import 'cubit/product_state.dart';

class ProductsPage extends StatefulWidget {
  const ProductsPage({required this.categoryRepository, super.key});

  final CategoryRepository categoryRepository;

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  final _nameController = TextEditingController();
  final _barcodeController = TextEditingController();
  final _sellingMinController = TextEditingController();
  final _sellingMaxController = TextEditingController();
  final _purchaseMinController = TextEditingController();
  final _purchaseMaxController = TextEditingController();
  final _quantityMinController = TextEditingController();
  final _quantityMaxController = TextEditingController();

  List<Category> _categories = const [];
  int? _selectedCategoryId;
  ProductStockStatusFilter _stockFilter = ProductStockStatusFilter.all;
  ProductActiveStatusFilter _activeFilter = ProductActiveStatusFilter.all;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _barcodeController.dispose();
    _sellingMinController.dispose();
    _sellingMaxController.dispose();
    _purchaseMinController.dispose();
    _purchaseMaxController.dispose();
    _quantityMinController.dispose();
    _quantityMaxController.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      final categories = await widget.categoryRepository.getCategories();
      if (mounted) {
        setState(() => _categories = categories);
      }
    } on Object {
      if (mounted) {
        _showMessage('Could not load product categories.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProductCubit, ProductState>(
      listener: (context, state) {
        if (state case ProductLoaded(message: final message?)) {
          _showMessage(message);
        }
      },
      builder: (context, state) {
        final products = switch (state) {
          ProductLoaded(:final products) => products,
          ProductError(:final products) => products,
          _ => const <Product>[],
        };

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PageHeader(
              title: 'Products Inventory',
              subtitle:
                  'Manage products, prices, stock, images, and sales activity.',
              actions: [
                AppButton(
                  label: 'Open Images Folder',
                  icon: Icons.folder_open_outlined,
                  tone: AppButtonTone.secondary,
                  onPressed: () => _showMessage(
                    'Open Images Folder is not implemented yet.',
                  ),
                ),
                AppButton(
                  label: 'Add Product',
                  icon: Icons.add,
                  onPressed: () => _showProductFormDialog(context),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _ProductSummaryGrid(products: products),
            const SizedBox(height: 24),
            _AdvancedFiltersCard(
              nameController: _nameController,
              barcodeController: _barcodeController,
              sellingMinController: _sellingMinController,
              sellingMaxController: _sellingMaxController,
              purchaseMinController: _purchaseMinController,
              purchaseMaxController: _purchaseMaxController,
              quantityMinController: _quantityMinController,
              quantityMaxController: _quantityMaxController,
              categories: _categories,
              selectedCategoryId: _selectedCategoryId,
              stockFilter: _stockFilter,
              activeFilter: _activeFilter,
              onCategoryChanged: (value) {
                setState(() => _selectedCategoryId = value);
              },
              onStockChanged: (value) {
                setState(() => _stockFilter = value);
              },
              onActiveChanged: (value) {
                setState(() => _activeFilter = value);
              },
              onReset: _resetFilters,
              onApply: _applyFilters,
            ),
            const SizedBox(height: 16),
            if (state is ProductLoading)
              const _StateCard(
                child: AppLoadingState(message: 'Loading products...'),
              )
            else if (state is ProductError && products.isEmpty)
              _StateCard(
                child: _ProductErrorState(
                  message: state.message,
                  onRetry: () => context.read<ProductCubit>().loadProducts(),
                ),
              )
            else if (products.isEmpty)
              const _StateCard(
                child: AppEmptyState(
                  title: 'No Products Found',
                  message: 'Products matching your filters will appear here.',
                  icon: Icons.inventory_2_outlined,
                ),
              )
            else
              _ProductsTable(
                products: products,
                onSell: (_) =>
                    _showMessage('Sales feature is not implemented yet.'),
                onDetails: (product) =>
                    _showProductDetailsDialog(context, product),
                onEdit: (product) =>
                    _showProductFormDialog(context, product: product),
                onDelete: (product) => _handleDeleteOrDeactivate(product),
              ),
            if (state is ProductError && products.isNotEmpty) ...[
              const SizedBox(height: 16),
              _InlineError(message: state.message),
            ],
          ],
        );
      },
    );
  }

  void _resetFilters() {
    _nameController.clear();
    _barcodeController.clear();
    _sellingMinController.clear();
    _sellingMaxController.clear();
    _purchaseMinController.clear();
    _purchaseMaxController.clear();
    _quantityMinController.clear();
    _quantityMaxController.clear();
    setState(() {
      _selectedCategoryId = null;
      _stockFilter = ProductStockStatusFilter.all;
      _activeFilter = ProductActiveStatusFilter.all;
    });
    context.read<ProductCubit>().loadProducts(filters: const ProductFilters());
  }

  void _applyFilters() {
    context.read<ProductCubit>().loadProducts(
      filters: ProductFilters(
        nameQuery: _nameController.text,
        barcodeQuery: _barcodeController.text,
        categoryId: _selectedCategoryId,
        sellingPriceMinMinor: _moneyToDaUnits(_sellingMinController.text),
        sellingPriceMaxMinor: _moneyToDaUnits(_sellingMaxController.text),
        purchasePriceMinMinor: _moneyToDaUnits(_purchaseMinController.text),
        purchasePriceMaxMinor: _moneyToDaUnits(_purchaseMaxController.text),
        quantityMin: _intOrNull(_quantityMinController.text),
        quantityMax: _intOrNull(_quantityMaxController.text),
        stockStatus: _stockFilter,
        activeStatus: _activeFilter,
      ),
    );
  }

  Future<void> _showProductFormDialog(
    BuildContext context, {
    Product? product,
  }) {
    final cubit = context.read<ProductCubit>();
    return showDialog<void>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(24),
          child: _ProductFormDialog(product: product, categories: _categories),
        ),
      ),
    );
  }

  Future<void> _showProductDetailsDialog(
    BuildContext context,
    Product product,
  ) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: _ProductDetailsDialog(product: product),
      ),
    );
  }

  Future<void> _handleDeleteOrDeactivate(Product product) async {
    final cubit = context.read<ProductCubit>();
    final canDelete = await cubit.canHardDeleteProduct(product.id);
    if (!mounted) return;

    final cubitForDialog = context.read<ProductCubit>();
    await showDialog<void>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: cubitForDialog,
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(24),
          child: canDelete
              ? _DeleteProductDialog(product: product)
              : _DeactivateProductDialog(product: product),
        ),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ProductSummaryGrid extends StatelessWidget {
  const _ProductSummaryGrid({required this.products});

  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    final total = products.length;
    final active = products.where((product) => product.isActive).length;
    final lowStock = products
        .where((product) => product.stockStatus == ProductStockStatus.lowStock)
        .length;
    final inventoryValue = products.fold<int>(
      0,
      (sum, product) =>
          sum + ((product.purchasePriceMinor ?? 0) * product.quantity),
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
              ? 2.0
              : columns == 2
              ? 2.55
              : 3.2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            AppSummaryCard(
              label: 'Total Products',
              value: total.toString(),
              detail: 'All SKU',
              icon: Icons.inventory_2_outlined,
              accentColor: AppTheme.primary,
            ),
            AppSummaryCard(
              label: 'Active Products',
              value: active.toString(),
              detail: total == 0
                  ? '0% active'
                  : '${active * 100 ~/ total}% active',
              icon: Icons.check_circle_outline,
              accentColor: const Color(0xFF059669),
            ),
            AppSummaryCard(
              label: 'Low Stock',
              value: lowStock.toString(),
              detail: 'Needs attention',
              icon: Icons.warning_amber_outlined,
              accentColor: AppTheme.danger,
            ),
            AppSummaryCard(
              label: 'Inventory Value',
              value: _formatMoney(inventoryValue),
              detail: 'Current cost',
              icon: Icons.account_balance_wallet_outlined,
              accentColor: const Color(0xFF0284C7),
            ),
          ],
        );
      },
    );
  }
}

class _AdvancedFiltersCard extends StatelessWidget {
  const _AdvancedFiltersCard({
    required this.nameController,
    required this.barcodeController,
    required this.sellingMinController,
    required this.sellingMaxController,
    required this.purchaseMinController,
    required this.purchaseMaxController,
    required this.quantityMinController,
    required this.quantityMaxController,
    required this.categories,
    required this.selectedCategoryId,
    required this.stockFilter,
    required this.activeFilter,
    required this.onCategoryChanged,
    required this.onStockChanged,
    required this.onActiveChanged,
    required this.onReset,
    required this.onApply,
  });

  final TextEditingController nameController;
  final TextEditingController barcodeController;
  final TextEditingController sellingMinController;
  final TextEditingController sellingMaxController;
  final TextEditingController purchaseMinController;
  final TextEditingController purchaseMaxController;
  final TextEditingController quantityMinController;
  final TextEditingController quantityMaxController;
  final List<Category> categories;
  final int? selectedCategoryId;
  final ProductStockStatusFilter stockFilter;
  final ProductActiveStatusFilter activeFilter;
  final ValueChanged<int?> onCategoryChanged;
  final ValueChanged<ProductStockStatusFilter> onStockChanged;
  final ValueChanged<ProductActiveStatusFilter> onActiveChanged;
  final VoidCallback onReset;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.filter_list, color: AppTheme.slate500, size: 20),
              SizedBox(width: 8),
              Text(
                'Advanced Filters',
                style: TextStyle(
                  color: AppTheme.slate900,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 1180
                  ? 4
                  : constraints.maxWidth >= 780
                  ? 2
                  : 1;

              return GridView.count(
                crossAxisCount: columns,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: columns == 1 ? 5.2 : 4.4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _FilterField(
                    label: 'Product Name',
                    hint: 'Name...',
                    controller: nameController,
                  ),
                  _FilterField(
                    label: 'Barcode',
                    hint: '000000000...',
                    controller: barcodeController,
                  ),
                  _CategoryFilter(
                    categories: categories,
                    selectedCategoryId: selectedCategoryId,
                    onChanged: onCategoryChanged,
                  ),
                  _RangeFilter(
                    label: 'Selling Price Range',
                    minController: sellingMinController,
                    maxController: sellingMaxController,
                  ),
                  _RangeFilter(
                    label: 'Purchase Price Range',
                    minController: purchaseMinController,
                    maxController: purchaseMaxController,
                  ),
                  _RangeFilter(
                    label: 'Quantity Range',
                    minController: quantityMinController,
                    maxController: quantityMaxController,
                  ),
                  _StockFilter(value: stockFilter, onChanged: onStockChanged),
                  _ActiveFilter(
                    value: activeFilter,
                    onChanged: onActiveChanged,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton(
                label: 'Reset Filters',
                tone: AppButtonTone.secondary,
                onPressed: onReset,
              ),
              const SizedBox(width: 12),
              AppButton(label: 'Apply Filters', onPressed: onApply),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProductsTable extends StatelessWidget {
  const _ProductsTable({
    required this.products,
    required this.onSell,
    required this.onDetails,
    required this.onEdit,
    required this.onDelete,
  });

  final List<Product> products;
  final ValueChanged<Product> onSell;
  final ValueChanged<Product> onDetails;
  final ValueChanged<Product> onEdit;
  final ValueChanged<Product> onDelete;

  @override
  Widget build(BuildContext context) {
    return AppDataTableContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DataTable(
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
              DataColumn(label: Text('PRODUCT')),
              DataColumn(label: Text('CATEGORY')),
              DataColumn(label: Text('BARCODE')),
              DataColumn(label: Text('PURCHASE PRICE'), numeric: true),
              DataColumn(label: Text('SELLING PRICE'), numeric: true),
              DataColumn(label: Text('QUANTITY'), numeric: true),
              DataColumn(label: Text('STOCK STATUS')),
              DataColumn(label: Text('ACTIVE STATUS')),
              DataColumn(label: Text('UPDATED AT')),
              DataColumn(label: Text('ACTIONS')),
            ],
            rows: products.map((product) => _productRow(product)).toList(),
          ),
          _ProductsPaginationFooter(total: products.length),
        ],
      ),
    );
  }

  DataRow _productRow(Product product) {
    return DataRow(
      color: WidgetStateProperty.resolveWith(
        (_) => !product.isActive ? const Color(0x22F1F5F9) : Colors.white,
      ),
      cells: [
        DataCell(
          Row(
            children: [
              _ProductThumb(product: product),
              const SizedBox(width: 12),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    style: const TextStyle(
                      color: AppTheme.slate900,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'ID: #SKU-${product.id.toString().padLeft(3, '0')}',
                    style: const TextStyle(
                      color: AppTheme.slate500,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        DataCell(Text(product.categoryName)),
        DataCell(
          Text(
            product.barcode ?? '-',
            style: const TextStyle(
              color: AppTheme.slate500,
              fontSize: 11,
              fontFamily: 'monospace',
            ),
          ),
        ),
        DataCell(Text(_formatNullableMoney(product.purchasePriceMinor))),
        DataCell(
          Text(
            _formatMoney(product.sellingPriceMinor),
            style: const TextStyle(
              color: AppTheme.slate900,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        DataCell(Text(product.quantity.toString())),
        DataCell(_StockBadge(status: product.stockStatus)),
        DataCell(_ActiveBadge(isActive: product.isActive)),
        DataCell(
          Text(
            _formatDateTime(product.updatedAtMs),
            style: const TextStyle(color: AppTheme.slate500, fontSize: 11),
          ),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ActionIconButton(
                icon: Icons.point_of_sale,
                color: AppTheme.primary,
                tooltip: 'Sell product',
                onPressed: () => onSell(product),
              ),
              _ActionIconButton(
                icon: Icons.visibility_outlined,
                color: AppTheme.slate700,
                tooltip: 'Details',
                onPressed: () => onDetails(product),
              ),
              _ActionIconButton(
                icon: Icons.edit_outlined,
                color: AppTheme.slate700,
                tooltip: 'Edit',
                onPressed: () => onEdit(product),
              ),
              _ActionIconButton(
                icon: Icons.block,
                color: AppTheme.danger,
                tooltip: 'Delete or deactivate',
                onPressed: () => onDelete(product),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProductFormDialog extends StatefulWidget {
  const _ProductFormDialog({required this.categories, this.product});

  final List<Category> categories;
  final Product? product;

  @override
  State<_ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<_ProductFormDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _barcodeController;
  late final TextEditingController _purchaseController;
  late final TextEditingController _sellingController;
  late final TextEditingController _quantityController;
  late final TextEditingController _imagePathController;

  int? _categoryId;
  bool _isActive = true;
  bool _isSaving = false;
  String? _errorText;

  bool get _isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _nameController = TextEditingController(text: product?.name ?? '');
    _barcodeController = TextEditingController(text: product?.barcode ?? '');
    _purchaseController = TextEditingController(
      text: product?.purchasePriceMinor == null
          ? ''
          : _daUnitsToDisplay(product!.purchasePriceMinor!),
    );
    _sellingController = TextEditingController(
      text: product == null ? '' : _daUnitsToDisplay(product.sellingPriceMinor),
    );
    _quantityController = TextEditingController(
      text: product?.quantity.toString() ?? '0',
    );
    _imagePathController = TextEditingController(
      text: product?.imagePath ?? '',
    );
    _categoryId = product?.categoryId ?? widget.categories.firstOrNull?.id;
    _isActive = product?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _barcodeController.dispose();
    _purchaseController.dispose();
    _sellingController.dispose();
    _quantityController.dispose();
    _imagePathController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogFrame(
      title: _isEditing ? 'Edit Product' : 'Add New Product',
      width: 760,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_errorText != null) ...[
            _InlineError(message: _errorText!),
            const SizedBox(height: 14),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              final twoColumns = constraints.maxWidth >= 560;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: _formFields(twoColumns: twoColumns),
              );
            },
          ),
          const SizedBox(height: 16),
          _ImagePathPreview(controller: _imagePathController),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton(
                label: 'Cancel',
                tone: AppButtonTone.secondary,
                onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 12),
              AppButton(
                label: 'Save Product',
                onPressed: _isSaving ? null : _save,
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _formFields({required bool twoColumns}) {
    final width = twoColumns ? 330.0 : 674.0;
    return [
      _DialogField(
        width: twoColumns ? 674 : width,
        label: 'Product Name *',
        hint: 'e.g. Coca Cola 1L',
        controller: _nameController,
      ),
      _DialogCategoryDropdown(
        width: width,
        categories: widget.categories,
        selectedCategoryId: _categoryId,
        onChanged: (value) => setState(() => _categoryId = value),
      ),
      _DialogField(
        width: width,
        label: 'Barcode',
        hint: '0000000000000',
        controller: _barcodeController,
      ),
      _DialogField(
        width: width,
        label: 'Purchase Price',
        hint: '0 DA',
        controller: _purchaseController,
      ),
      _DialogField(
        width: width,
        label: 'Selling Price *',
        hint: '0 DA',
        controller: _sellingController,
      ),
      _DialogField(
        width: width,
        label: _isEditing ? 'Current Quantity *' : 'Initial Quantity *',
        hint: '0',
        controller: _quantityController,
      ),
      SizedBox(
        width: width,
        child: _ActiveStatusTogglePreview(
          isActive: _isActive,
          onChanged: (value) => setState(() => _isActive = value),
        ),
      ),
    ];
  }

  Future<void> _save() async {
    final input = _buildInput();
    if (input == null) return;

    setState(() => _isSaving = true);
    final cubit = context.read<ProductCubit>();
    if (_isEditing) {
      await cubit.updateProduct(productId: widget.product!.id, input: input);
    } else {
      await cubit.createProduct(input);
    }
    if (!mounted) return;
    setState(() => _isSaving = false);
    final state = cubit.state;
    if (state is ProductError) {
      setState(() => _errorText = state.message);
      return;
    }
    Navigator.of(context).pop();
  }

  ProductInput? _buildInput() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = 'Product name is required.');
      return null;
    }
    if (_categoryId == null) {
      setState(() => _errorText = 'Product category is required.');
      return null;
    }
    final sellingPriceText = _sellingController.text.trim();
    if (sellingPriceText.isEmpty) {
      setState(() => _errorText = 'Selling price is required.');
      return null;
    }
    final sellingPrice = _moneyToDaUnits(sellingPriceText);
    if (sellingPrice == null) {
      setState(() => _errorText = 'Selling price must be a whole DA amount.');
      return null;
    }

    final purchasePriceText = _purchaseController.text.trim();
    final purchasePrice = _moneyToDaUnits(purchasePriceText);
    if (purchasePriceText.isNotEmpty && purchasePrice == null) {
      setState(() => _errorText = 'Purchase price must be a whole DA amount.');
      return null;
    }

    final quantityText = _quantityController.text.trim();
    if (quantityText.isEmpty) {
      setState(() => _errorText = 'Quantity is required.');
      return null;
    }
    final quantity = _intOrNull(quantityText);
    if (quantity == null) {
      setState(() => _errorText = 'Quantity must be a valid whole number.');
      return null;
    }

    return ProductInput(
      name: name,
      categoryId: _categoryId!,
      barcode: _barcodeController.text,
      purchasePriceMinor: purchasePrice,
      sellingPriceMinor: sellingPrice,
      quantity: quantity,
      imagePath: _imagePathController.text,
      isActive: _isActive,
    );
  }
}

class _ProductDetailsDialog extends StatelessWidget {
  const _ProductDetailsDialog({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    return AppDialogFrame(
      title: 'Product Details',
      width: 640,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.slate900,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                _ProductThumb(product: product, size: 76),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'ID: #SKU-${product.id.toString().padLeft(3, '0')}',
                        style: const TextStyle(
                          color: Color(0xFFBFDBFE),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .8,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 22,
            runSpacing: 18,
            children: [
              _DetailFact(label: 'Category', value: product.categoryName),
              _DetailFact(label: 'Barcode', value: product.barcode ?? '-'),
              _DetailFact(
                label: 'Prices (P/S)',
                value:
                    '${_formatNullableMoney(product.purchasePriceMinor)} / ${_formatMoney(product.sellingPriceMinor)}',
              ),
              _DetailFact(
                label: 'Quantity',
                value: '${product.quantity} Units',
              ),
              _DetailFact(
                label: 'Stock Status',
                child: _StockBadge(status: product.stockStatus),
              ),
              _DetailFact(
                label: 'Active',
                child: _ActiveBadge(isActive: product.isActive),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Sales summary and recent activity will be available after the Sales module is implemented.',
              style: TextStyle(
                color: AppTheme.slate500,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton(
                label: 'Close',
                tone: AppButtonTone.secondary,
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 12),
              AppButton(
                label: 'Edit Product',
                icon: Icons.edit_outlined,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeleteProductDialog extends StatefulWidget {
  const _DeleteProductDialog({required this.product});

  final Product product;

  @override
  State<_DeleteProductDialog> createState() => _DeleteProductDialogState();
}

class _DeleteProductDialogState extends State<_DeleteProductDialog> {
  bool _isDeleting = false;

  @override
  Widget build(BuildContext context) {
    return AppDialogFrame(
      title: 'Delete Product?',
      width: 440,
      child: Column(
        children: [
          const Icon(
            Icons.delete_forever_outlined,
            color: AppTheme.danger,
            size: 42,
          ),
          const SizedBox(height: 16),
          Text(
            '"${widget.product.name}" has no sales history and can be permanently deleted.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.slate700,
              height: 1.45,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Cancel',
                  tone: AppButtonTone.secondary,
                  onPressed: _isDeleting
                      ? null
                      : () => Navigator.of(context).pop(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  label: 'Confirm Delete',
                  tone: AppButtonTone.danger,
                  onPressed: _isDeleting ? null : _delete,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _delete() async {
    setState(() => _isDeleting = true);
    await context.read<ProductCubit>().deleteProduct(widget.product.id);
    if (!mounted) return;
    setState(() => _isDeleting = false);
    if (context.read<ProductCubit>().state is! ProductError) {
      Navigator.of(context).pop();
    }
  }
}

class _DeactivateProductDialog extends StatefulWidget {
  const _DeactivateProductDialog({required this.product});

  final Product product;

  @override
  State<_DeactivateProductDialog> createState() =>
      _DeactivateProductDialogState();
}

class _DeactivateProductDialogState extends State<_DeactivateProductDialog> {
  bool _isSaving = false;

  @override
  Widget build(BuildContext context) {
    return AppDialogFrame(
      title: 'Deactivate Product?',
      width: 440,
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppTheme.danger.withValues(alpha: .10),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.warning_amber_outlined,
              color: AppTheme.danger,
              size: 36,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'This product has sales history, so it will be deactivated instead of deleted. It will remain visible in old sales records.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.slate700,
              height: 1.45,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 24),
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
                child: AppButton(
                  label: 'Deactivate',
                  tone: AppButtonTone.danger,
                  onPressed: _isSaving ? null : _deactivate,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _deactivate() async {
    setState(() => _isSaving = true);
    await context.read<ProductCubit>().deactivateProduct(widget.product.id);
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (context.read<ProductCubit>().state is! ProductError) {
      Navigator.of(context).pop();
    }
  }
}

class _FilterField extends StatelessWidget {
  const _FilterField({
    required this.label,
    required this.hint,
    required this.controller,
  });

  final String label;
  final String hint;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return _LabeledBox(
      label: label,
      child: AppTextField(hintText: hint, controller: controller),
    );
  }
}

class _RangeFilter extends StatelessWidget {
  const _RangeFilter({
    required this.label,
    required this.minController,
    required this.maxController,
  });

  final String label;
  final TextEditingController minController;
  final TextEditingController maxController;

  @override
  Widget build(BuildContext context) {
    return _LabeledBox(
      label: label,
      child: Row(
        children: [
          Expanded(
            child: AppTextField(hintText: 'Min', controller: minController),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AppTextField(hintText: 'Max', controller: maxController),
          ),
        ],
      ),
    );
  }
}

class _CategoryFilter extends StatelessWidget {
  const _CategoryFilter({
    required this.categories,
    required this.selectedCategoryId,
    required this.onChanged,
  });

  final List<Category> categories;
  final int? selectedCategoryId;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return _LabeledBox(
      label: 'Category',
      child: DropdownButtonFormField<int?>(
        initialValue: selectedCategoryId,
        items: [
          const DropdownMenuItem<int?>(
            value: null,
            child: Text('All Categories'),
          ),
          ...categories.map(
            (category) => DropdownMenuItem<int?>(
              value: category.id,
              child: Text(category.name),
            ),
          ),
        ],
        onChanged: onChanged,
        decoration: const InputDecoration(
          fillColor: Colors.white,
          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        ),
      ),
    );
  }
}

class _StockFilter extends StatelessWidget {
  const _StockFilter({required this.value, required this.onChanged});

  final ProductStockStatusFilter value;
  final ValueChanged<ProductStockStatusFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return _EnumDropdown<ProductStockStatusFilter>(
      label: 'Stock Status',
      value: value,
      values: ProductStockStatusFilter.values,
      labelFor: (value) => switch (value) {
        ProductStockStatusFilter.all => 'All stock',
        ProductStockStatusFilter.inStock => 'In stock',
        ProductStockStatusFilter.lowStock => 'Low stock',
        ProductStockStatusFilter.outOfStock => 'Out of stock',
      },
      onChanged: onChanged,
    );
  }
}

class _ActiveFilter extends StatelessWidget {
  const _ActiveFilter({required this.value, required this.onChanged});

  final ProductActiveStatusFilter value;
  final ValueChanged<ProductActiveStatusFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return _EnumDropdown<ProductActiveStatusFilter>(
      label: 'Active Status',
      value: value,
      values: ProductActiveStatusFilter.values,
      labelFor: (value) => switch (value) {
        ProductActiveStatusFilter.all => 'All status',
        ProductActiveStatusFilter.active => 'Active',
        ProductActiveStatusFilter.inactive => 'Inactive',
      },
      onChanged: onChanged,
    );
  }
}

class _EnumDropdown<T> extends StatelessWidget {
  const _EnumDropdown({
    required this.label,
    required this.value,
    required this.values,
    required this.labelFor,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<T> values;
  final String Function(T value) labelFor;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return _LabeledBox(
      label: label,
      child: DropdownButtonFormField<T>(
        initialValue: value,
        items: values
            .map(
              (item) =>
                  DropdownMenuItem<T>(value: item, child: Text(labelFor(item))),
            )
            .toList(),
        onChanged: (value) {
          if (value != null) onChanged(value);
        },
        decoration: const InputDecoration(
          fillColor: Colors.white,
          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        ),
      ),
    );
  }
}

class _DialogField extends StatelessWidget {
  const _DialogField({
    required this.width,
    required this.label,
    required this.hint,
    required this.controller,
  });

  final double width;
  final String label;
  final String hint;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: _LabeledBox(
        label: label,
        child: TextField(
          controller: controller,
          decoration: InputDecoration(hintText: hint),
        ),
      ),
    );
  }
}

class _DialogCategoryDropdown extends StatelessWidget {
  const _DialogCategoryDropdown({
    required this.width,
    required this.categories,
    required this.selectedCategoryId,
    required this.onChanged,
  });

  final double width;
  final List<Category> categories;
  final int? selectedCategoryId;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: _LabeledBox(
        label: 'Category *',
        child: DropdownButtonFormField<int>(
          initialValue: selectedCategoryId,
          items: categories
              .map(
                (category) => DropdownMenuItem<int>(
                  value: category.id,
                  child: Text(category.name),
                ),
              )
              .toList(),
          onChanged: onChanged,
          decoration: const InputDecoration(
            fillColor: Colors.white,
            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          ),
        ),
      ),
    );
  }
}

class _LabeledBox extends StatelessWidget {
  const _LabeledBox({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: AppTheme.slate500,
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: .5,
          ),
        ),
        const SizedBox(height: 7),
        child,
      ],
    );
  }
}

class _ProductThumb extends StatelessWidget {
  const _ProductThumb({required this.product, this.size = 42});

  final Product product;
  final double size;

  @override
  Widget build(BuildContext context) {
    final hasImage = product.imagePath != null;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: hasImage ? AppTheme.primary : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: hasImage
          ? Center(
              child: Text(
                _initials(product.name),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
            )
          : const Icon(Icons.image_outlined, color: Color(0xFFCBD5E1)),
    );
  }
}

class _ImagePathPreview extends StatelessWidget {
  const _ImagePathPreview({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.slate200, width: 1.4),
        color: const Color(0xFFF8FAFC),
      ),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.slate200),
            ),
            child: const Icon(Icons.image_outlined, color: Color(0xFFCBD5E1)),
          ),
          const SizedBox(height: 12),
          AppTextField(
            hintText: 'Optional image path from images/products/',
            controller: controller,
          ),
          const SizedBox(height: 10),
          const Text(
            'Images are stored in Documents/ShopApp/images/products/. Choose/Remove buttons will be implemented later.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.slate500, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _ActiveStatusTogglePreview extends StatelessWidget {
  const _ActiveStatusTogglePreview({
    required this.isActive,
    required this.onChanged,
  });

  final bool isActive;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Active Status',
              style: TextStyle(
                color: AppTheme.slate700,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Switch(value: isActive, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _StockBadge extends StatelessWidget {
  const _StockBadge({required this.status});

  final ProductStockStatus status;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      ProductStockStatus.inStock => const AppStatusBadge(
        label: 'In stock',
        backgroundColor: Color(0xFFD1FAE5),
        foregroundColor: Color(0xFF047857),
      ),
      ProductStockStatus.lowStock => const AppStatusBadge(
        label: 'Low stock',
        backgroundColor: Color(0xFFFFEDD5),
        foregroundColor: Color(0xFFC2410C),
      ),
      ProductStockStatus.outOfStock => const AppStatusBadge(
        label: 'Out of stock',
        backgroundColor: Color(0xFFFFDAD6),
        foregroundColor: AppTheme.danger,
      ),
    };
  }
}

class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return isActive
        ? const AppStatusBadge(
            label: 'Active',
            backgroundColor: Color(0xFFDBEAFE),
            foregroundColor: Color(0xFF1D4ED8),
          )
        : const AppStatusBadge(
            label: 'Inactive',
            backgroundColor: Color(0xFFF1F5F9),
            foregroundColor: AppTheme.slate500,
          );
  }
}

class _ActionIconButton extends StatelessWidget {
  const _ActionIconButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon),
        tooltip: tooltip,
        color: color,
        iconSize: 18,
        style: IconButton.styleFrom(
          backgroundColor: color.withValues(alpha: .08),
          hoverColor: color.withValues(alpha: .14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
      ),
    );
  }
}

class _DetailFact extends StatelessWidget {
  const _DetailFact({required this.label, this.value, this.child});

  final String label;
  final String? value;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              color: AppTheme.slate500,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: .5,
            ),
          ),
          const SizedBox(height: 5),
          child ??
              Text(
                value ?? '',
                style: const TextStyle(
                  color: AppTheme.slate900,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
        ],
      ),
    );
  }
}

class _ProductsPaginationFooter extends StatelessWidget {
  const _ProductsPaginationFooter({required this.total});

  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1260,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppTheme.slate200)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Showing $total of $total products',
              style: const TextStyle(color: AppTheme.slate500, fontSize: 12),
            ),
          ),
          _PageButton(label: 'Previous', onPressed: () {}),
          const SizedBox(width: 6),
          _PageButton(label: '1', isActive: true, onPressed: () {}),
          const SizedBox(width: 6),
          _PageButton(label: 'Next', onPressed: () {}),
        ],
      ),
    );
  }
}

class _PageButton extends StatelessWidget {
  const _PageButton({
    required this.label,
    required this.onPressed,
    this.isActive = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: isActive ? AppTheme.primary : Colors.white,
        foregroundColor: isActive ? Colors.white : AppTheme.slate700,
        side: BorderSide(
          color: isActive ? AppTheme.primary : AppTheme.slate200,
        ),
        minimumSize: const Size(36, 32),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Text(label),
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
      child: Center(child: child),
    );
  }
}

class _ProductErrorState extends StatelessWidget {
  const _ProductErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppTheme.danger.withValues(alpha: .10),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.storage_outlined, color: AppTheme.danger),
        ),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppTheme.danger,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 14),
        AppButton(
          label: 'Try Again',
          tone: AppButtonTone.danger,
          onPressed: onRetry,
        ),
      ],
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.danger.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.danger.withValues(alpha: .18)),
      ),
      child: Text(
        message,
        style: const TextStyle(
          color: AppTheme.danger,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

int? _moneyToDaUnits(String value) {
  final normalized = value.replaceAll('DA', '').replaceAll(',', '').trim();
  if (normalized.isEmpty) return null;
  if (normalized.contains('.')) return null;
  final parsed = int.tryParse(normalized);
  if (parsed == null || parsed < 0) return null;
  return parsed;
}

int? _intOrNull(String value) {
  final normalized = value.trim();
  if (normalized.isEmpty) return null;
  final parsed = int.tryParse(normalized);
  if (parsed == null || parsed < 0) return null;
  return parsed;
}

String _formatMoney(int daUnits) => '${_daUnitsToDisplay(daUnits)} DA';

String _formatNullableMoney(int? daUnits) {
  return daUnits == null ? '-' : _formatMoney(daUnits);
}

String _daUnitsToDisplay(int daUnits) => _formatNumber(daUnits);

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

String _formatDateTime(int timestampMs) {
  final date = DateTime.fromMillisecondsSinceEpoch(
    timestampMs,
    isUtc: true,
  ).toLocal();
  return '${_monthNames[date.month - 1]} ${date.day}, ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

String _initials(String name) {
  final parts = name.split(' ').where((part) => part.isNotEmpty).take(2);
  return parts.map((part) => part.characters.first).join().toUpperCase();
}

const _monthNames = [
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
