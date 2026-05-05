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
import '../domain/category.dart';
import 'cubit/category_cubit.dart';
import 'cubit/category_state.dart';

enum _UsageFilter { all, used, empty }

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key});

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  final _searchController = TextEditingController();
  _UsageFilter _usageFilter = _UsageFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CategoryCubit, CategoryState>(
      listener: (context, state) {
        if (state case CategoryLoaded(message: final message?)) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
        }
      },
      builder: (context, state) {
        final categories = switch (state) {
          CategoryLoaded(:final categories) => categories,
          CategoryError(:final categories) => categories,
          _ => const <Category>[],
        };
        final visibleCategories = _applyUsageFilter(categories);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PageHeader(
              title: 'Categories',
              subtitle: 'Organize products into simple searchable groups.',
              actions: [
                AppButton(
                  label: 'Refresh',
                  icon: Icons.refresh,
                  tone: AppButtonTone.secondary,
                  onPressed: () =>
                      context.read<CategoryCubit>().loadCategories(),
                ),
                AppButton(
                  label: 'Add Category',
                  icon: Icons.add,
                  onPressed: () => _showCategoryFormDialog(context),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _CategorySummaryGrid(categories: categories),
            const SizedBox(height: 24),
            _CategoryFilters(
              searchController: _searchController,
              usageFilter: _usageFilter,
              onSearchChanged: (value) {
                context.read<CategoryCubit>().searchCategories(value);
              },
              onUsageFilterChanged: (filter) {
                setState(() => _usageFilter = filter);
              },
              onReset: () {
                _searchController.clear();
                setState(() => _usageFilter = _UsageFilter.all);
                context.read<CategoryCubit>().searchCategories('');
              },
            ),
            const SizedBox(height: 16),
            if (state is CategoryLoading)
              const _StateCard(
                child: AppLoadingState(message: 'Loading categories...'),
              )
            else if (state is CategoryError && categories.isEmpty)
              _StateCard(
                child: _ErrorState(
                  message: state.message,
                  onRetry: () => context.read<CategoryCubit>().loadCategories(),
                ),
              )
            else if (visibleCategories.isEmpty)
              const _StateCard(
                child: AppEmptyState(
                  title: 'No Categories Found',
                  message: 'No results match your search criteria.',
                  icon: Icons.search_off,
                ),
              )
            else
              _CategoriesTable(
                categories: visibleCategories,
                onEdit: (category) =>
                    _showCategoryFormDialog(context, category: category),
                onDelete: (category) => _handleDelete(context, category),
              ),
            if (state is CategoryError && categories.isNotEmpty) ...[
              const SizedBox(height: 16),
              _InlineError(message: state.message),
            ],
          ],
        );
      },
    );
  }

  List<Category> _applyUsageFilter(List<Category> categories) {
    return switch (_usageFilter) {
      _UsageFilter.all => categories,
      _UsageFilter.used =>
        categories.where((category) => category.isUsed).toList(),
      _UsageFilter.empty =>
        categories.where((category) => !category.isUsed).toList(),
    };
  }

  Future<void> _showCategoryFormDialog(
    BuildContext context, {
    Category? category,
  }) async {
    final cubit = context.read<CategoryCubit>();
    await showDialog<void>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(24),
          child: _CategoryFormDialog(category: category),
        ),
      ),
    );
  }

  Future<void> _handleDelete(BuildContext context, Category category) async {
    if (category.isUsed) {
      await showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(24),
          child: const _CannotDeleteDialog(),
        ),
      );
      return;
    }

    final cubit = context.read<CategoryCubit>();
    await showDialog<void>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(24),
          child: _DeleteCategoryDialog(category: category),
        ),
      ),
    );
  }
}

class _CategorySummaryGrid extends StatelessWidget {
  const _CategorySummaryGrid({required this.categories});

  final List<Category> categories;

  @override
  Widget build(BuildContext context) {
    final total = categories.length;
    final used = categories.where((category) => category.isUsed).length;
    final empty = total - used;
    final linkedProducts = categories.fold<int>(
      0,
      (sum, category) => sum + category.productsCount,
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
              ? 2.65
              : 3.3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            AppSummaryCard(
              label: 'Total Categories',
              value: total.toString(),
              detail: 'All product groups',
              icon: Icons.category_outlined,
              accentColor: AppTheme.primary,
            ),
            AppSummaryCard(
              label: 'Used Categories',
              value: used.toString(),
              detail: 'Linked to products',
              icon: Icons.check_circle_outline,
              accentColor: const Color(0xFF059669),
            ),
            AppSummaryCard(
              label: 'Empty Categories',
              value: empty.toString(),
              detail: 'Safe to delete',
              icon: Icons.warning_amber_outlined,
              accentColor: const Color(0xFFF97316),
            ),
            AppSummaryCard(
              label: 'Total Products Linked',
              value: linkedProducts.toString(),
              detail: 'Across categories',
              icon: Icons.link,
              accentColor: const Color(0xFF0284C7),
            ),
          ],
        );
      },
    );
  }
}

class _CategoryFilters extends StatelessWidget {
  const _CategoryFilters({
    required this.searchController,
    required this.usageFilter,
    required this.onSearchChanged,
    required this.onUsageFilterChanged,
    required this.onReset,
  });

  final TextEditingController searchController;
  final _UsageFilter usageFilter;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<_UsageFilter> onUsageFilterChanged;
  final VoidCallback onReset;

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
          final isNarrow = constraints.maxWidth < 720;
          final searchField = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _FilterLabel('Search'),
              const SizedBox(height: 8),
              AppTextField.search(
                hintText: 'Search category by name...',
                controller: searchController,
                onChanged: onSearchChanged,
              ),
            ],
          );
          final dropdown = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _FilterLabel('Usage Filter'),
              const SizedBox(height: 8),
              AppDropdown(
                value: _usageFilterLabel(usageFilter),
                items: const ['All', 'Used', 'Empty'],
                onChanged: (value) {
                  if (value == null) return;
                  onUsageFilterChanged(_usageFilterFromLabel(value));
                },
              ),
            ],
          );

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                searchField,
                const SizedBox(height: 12),
                dropdown,
                const SizedBox(height: 12),
                _ResetFiltersText(onTap: onReset),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: searchField),
              const SizedBox(width: 16),
              SizedBox(width: 190, child: dropdown),
              const SizedBox(width: 16),
              Padding(
                padding: const EdgeInsets.only(bottom: 13),
                child: _ResetFiltersText(onTap: onReset),
              ),
            ],
          );
        },
      ),
    );
  }

  static String _usageFilterLabel(_UsageFilter filter) {
    return switch (filter) {
      _UsageFilter.all => 'All',
      _UsageFilter.used => 'Used',
      _UsageFilter.empty => 'Empty',
    };
  }

  static _UsageFilter _usageFilterFromLabel(String value) {
    return switch (value) {
      'Used' => _UsageFilter.used,
      'Empty' => _UsageFilter.empty,
      _ => _UsageFilter.all,
    };
  }
}

class _CategoriesTable extends StatelessWidget {
  const _CategoriesTable({
    required this.categories,
    required this.onEdit,
    required this.onDelete,
  });

  final List<Category> categories;
  final ValueChanged<Category> onEdit;
  final ValueChanged<Category> onDelete;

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
              DataColumn(label: Text('CATEGORY ID')),
              DataColumn(label: Text('NAME')),
              DataColumn(label: Text('PRODUCTS COUNT'), numeric: true),
              DataColumn(label: Text('CREATED AT')),
              DataColumn(label: Text('UPDATED AT')),
              DataColumn(label: Text('STATUS')),
              DataColumn(label: Text('ACTIONS')),
            ],
            rows: categories
                .map(
                  (category) =>
                      _dataRow(category, onEdit: onEdit, onDelete: onDelete),
                )
                .toList(),
          ),
          _PaginationFooter(total: categories.length),
        ],
      ),
    );
  }

  static DataRow _dataRow(
    Category category, {
    required ValueChanged<Category> onEdit,
    required ValueChanged<Category> onDelete,
  }) {
    final isEmpty = !category.isUsed;

    return DataRow(
      color: WidgetStateProperty.resolveWith(
        (_) => isEmpty ? const Color(0x14F97316) : Colors.white,
      ),
      cells: [
        DataCell(Text('C-${category.id.toString().padLeft(3, '0')}')),
        DataCell(
          Text(
            category.name,
            style: const TextStyle(
              color: AppTheme.slate900,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        DataCell(Text(category.productsCount.toString())),
        DataCell(Text(_formatDate(category.createdAtMs), style: _dateStyle)),
        DataCell(Text(_formatDate(category.updatedAtMs), style: _dateStyle)),
        DataCell(
          isEmpty
              ? const AppStatusBadge(
                  label: 'Empty',
                  backgroundColor: Color(0xFFF1F5F9),
                  foregroundColor: AppTheme.slate500,
                )
              : const AppStatusBadge(
                  label: 'Used',
                  backgroundColor: Color(0xFFD1FAE5),
                  foregroundColor: Color(0xFF047857),
                ),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: () => onEdit(category),
                icon: const Icon(Icons.edit_outlined),
                color: AppTheme.primary,
                iconSize: 18,
                tooltip: 'Edit category',
              ),
              IconButton(
                onPressed: () => onDelete(category),
                icon: const Icon(Icons.delete_outline),
                color: isEmpty ? AppTheme.danger : const Color(0xFFCBD5E1),
                disabledColor: const Color(0xFFCBD5E1),
                iconSize: 18,
                tooltip: isEmpty
                    ? 'Delete category'
                    : 'Used categories cannot be deleted',
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _formatDate(int timestampMs) {
    final date = DateTime.fromMillisecondsSinceEpoch(
      timestampMs,
      isUtc: true,
    ).toLocal();
    final month = _monthNames[date.month - 1];
    return '$month ${date.day}, ${date.year}';
  }

  static const _monthNames = [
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

  static const _dateStyle = TextStyle(color: AppTheme.slate500, fontSize: 12);
}

class _PaginationFooter extends StatelessWidget {
  const _PaginationFooter({required this.total});

  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 960,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(top: BorderSide(color: AppTheme.slate200)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Showing $total of $total categories',
              style: const TextStyle(color: AppTheme.slate500, fontSize: 12),
            ),
          ),
          _PageButton(label: 'Previous', enabled: false, onPressed: () {}),
          const SizedBox(width: 6),
          _PageButton(label: '1', isActive: true, onPressed: () {}),
          const SizedBox(width: 6),
          _PageButton(label: 'Next', enabled: false, onPressed: () {}),
        ],
      ),
    );
  }
}

class _CategoryFormDialog extends StatefulWidget {
  const _CategoryFormDialog({this.category});

  final Category? category;

  @override
  State<_CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends State<_CategoryFormDialog> {
  late final TextEditingController _controller;
  String? _errorText;
  bool _isSaving = false;

  bool get _isEditing => widget.category != null;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.category?.name ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogFrame(
      title: _isEditing ? 'Edit Category' : 'Add Category',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _FilterLabel('Category Name *'),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'e.g. Frozen Foods',
              errorText: _errorText,
            ),
            onChanged: (_) {
              if (_errorText != null) {
                setState(() => _errorText = null);
              }
            },
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 24),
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
                label: _isEditing ? 'Save Changes' : 'Save Category',
                onPressed: _isSaving ? null : _save,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = 'Category name is required.');
      return;
    }

    setState(() => _isSaving = true);
    final cubit = context.read<CategoryCubit>();
    if (_isEditing) {
      await cubit.updateCategory(categoryId: widget.category!.id, name: name);
    } else {
      await cubit.createCategory(name);
    }
    if (!mounted) return;
    setState(() => _isSaving = false);

    final state = cubit.state;
    if (state is CategoryError) {
      setState(() => _errorText = state.message);
      return;
    }

    Navigator.of(context).pop();
  }
}

class _CannotDeleteDialog extends StatelessWidget {
  const _CannotDeleteDialog();

  @override
  Widget build(BuildContext context) {
    return AppDialogFrame(
      title: 'Cannot Delete Category',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.warning_amber_outlined, color: Color(0xFFF97316)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'This category is used by products. Move or edit those products before deleting the category.',
                  style: TextStyle(
                    color: AppTheme.slate700,
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton(
                label: 'Back',
                tone: AppButtonTone.secondary,
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 12),
              AppButton(
                label: 'View Products',
                tone: AppButtonTone.secondary,
                icon: Icons.inventory_2_outlined,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeleteCategoryDialog extends StatefulWidget {
  const _DeleteCategoryDialog({required this.category});

  final Category category;

  @override
  State<_DeleteCategoryDialog> createState() => _DeleteCategoryDialogState();
}

class _DeleteCategoryDialogState extends State<_DeleteCategoryDialog> {
  bool _isDeleting = false;

  @override
  Widget build(BuildContext context) {
    return AppDialogFrame(
      title: 'Delete Category?',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.delete_forever_outlined, color: AppTheme.danger),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'This category has no linked products. Are you sure you want to permanently remove "${widget.category.name}"?',
                  style: const TextStyle(
                    color: AppTheme.slate700,
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton(
                label: 'Cancel',
                tone: AppButtonTone.secondary,
                onPressed: _isDeleting
                    ? null
                    : () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 12),
              AppButton(
                label: 'Confirm Delete',
                tone: AppButtonTone.danger,
                onPressed: _isDeleting ? null : _delete,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _delete() async {
    setState(() => _isDeleting = true);
    await context.read<CategoryCubit>().deleteCategory(widget.category.id);
    if (!mounted) return;
    setState(() => _isDeleting = false);
    if (context.read<CategoryCubit>().state is! CategoryError) {
      Navigator.of(context).pop();
    }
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

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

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

class _PageButton extends StatelessWidget {
  const _PageButton({
    required this.label,
    required this.onPressed,
    this.enabled = true,
    this.isActive = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool enabled;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: enabled ? onPressed : null,
      style: OutlinedButton.styleFrom(
        backgroundColor: isActive ? AppTheme.primary : Colors.white,
        foregroundColor: isActive ? Colors.white : AppTheme.slate700,
        disabledForegroundColor: AppTheme.slate500,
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

class _FilterLabel extends StatelessWidget {
  const _FilterLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        color: AppTheme.slate500,
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: .5,
      ),
    );
  }
}

class _ResetFiltersText extends StatelessWidget {
  const _ResetFiltersText({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: const Text(
        'Reset Filters',
        style: TextStyle(
          color: AppTheme.primary,
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
