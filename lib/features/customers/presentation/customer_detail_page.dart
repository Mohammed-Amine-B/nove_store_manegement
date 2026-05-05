import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/app_theme.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/app_loading_state.dart';
import '../../../core/widgets/app_status_badge.dart';
import '../../../core/widgets/app_summary_card.dart';
import '../../../core/widgets/data_table_container.dart';
import '../../../core/widgets/page_header.dart';
import '../domain/customer_detail.dart';
import 'cubit/customer_detail_cubit.dart';
import 'cubit/customer_detail_state.dart';

class CustomerDetailMockData {
  const CustomerDetailMockData({
    required this.id,
    required this.name,
    required this.phone,
    required this.note,
    required this.isActive,
    required this.totalDebt,
    required this.totalPaid,
    required this.salesCount,
    required this.lastSale,
  });

  final String id;
  final String name;
  final String? phone;
  final String note;
  final bool isActive;
  final int totalDebt;
  final int totalPaid;
  final int salesCount;
  final String lastSale;
}

class CustomerDetailPage extends StatelessWidget {
  const CustomerDetailPage({
    required this.customer,
    required this.onBack,
    required this.onEditCustomer,
    required this.onPayment,
    required this.onCustomerSale,
    required this.onVoidPayment,
    super.key,
  });

  final CustomerDetailMockData customer;
  final VoidCallback onBack;
  final VoidCallback onEditCustomer;
  final VoidCallback onPayment;
  final VoidCallback onCustomerSale;
  final VoidCallback onVoidPayment;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CustomerDetailCubit, CustomerDetailState>(
      builder: (context, state) {
        if (state is CustomerDetailLoading) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _CustomerDetailHeader(
                onBack: onBack,
                onEditCustomer: onEditCustomer,
                onPayment: onPayment,
                onCustomerSale: onCustomerSale,
              ),
              const SizedBox(height: 24),
              const AppLoadingState(message: 'Loading customer details...'),
            ],
          );
        }

        if (state is CustomerDetailError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _CustomerDetailHeader(
                onBack: onBack,
                onEditCustomer: onEditCustomer,
                onPayment: onPayment,
                onCustomerSale: onCustomerSale,
              ),
              const SizedBox(height: 24),
              AppEmptyState(
                title: 'Could not load customer details',
                message: state.message,
                icon: Icons.storage_outlined,
              ),
            ],
          );
        }

        final viewData = state is CustomerDetailLoaded
            ? _DetailViewData.fromDetail(state.detail)
            : _DetailViewData.fromMock(customer);
        final sales = state is CustomerDetailLoaded
            ? state.detail.sales.map(_SaleRow.fromDomain).toList()
            : _mockSales;
        final payments = state is CustomerDetailLoaded
            ? state.detail.payments.map(_PaymentRow.fromDomain).toList()
            : _mockPayments;

        return _CustomerDetailContent(
          customer: viewData,
          sales: sales,
          payments: payments,
          onBack: onBack,
          onEditCustomer: onEditCustomer,
          onPayment: onPayment,
          onCustomerSale: onCustomerSale,
          onVoidPayment: onVoidPayment,
        );
      },
    );
  }
}

class _CustomerDetailContent extends StatelessWidget {
  const _CustomerDetailContent({
    required this.customer,
    required this.sales,
    required this.payments,
    required this.onBack,
    required this.onEditCustomer,
    required this.onPayment,
    required this.onCustomerSale,
    required this.onVoidPayment,
  });

  final _DetailViewData customer;
  final List<_SaleRow> sales;
  final List<_PaymentRow> payments;
  final VoidCallback onBack;
  final VoidCallback onEditCustomer;
  final VoidCallback onPayment;
  final VoidCallback onCustomerSale;
  final VoidCallback onVoidPayment;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CustomerDetailHeader(
          onBack: onBack,
          onEditCustomer: onEditCustomer,
          onPayment: onPayment,
          onCustomerSale: onCustomerSale,
        ),
        const SizedBox(height: 24),
        LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth < 1050;
            final info = _CustomerInfoCard(customer: customer);
            final main = Column(
              children: [
                _DetailSummaryGrid(customer: customer),
                const SizedBox(height: 18),
                _CustomerSalesHistoryTable(rows: sales),
                const SizedBox(height: 18),
                _PaymentHistoryTable(
                  rows: payments,
                  onVoidPayment: onVoidPayment,
                ),
              ],
            );
            if (narrow) {
              return Column(children: [info, const SizedBox(height: 18), main]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 360, child: info),
                const SizedBox(width: 18),
                Expanded(child: main),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        const _DetailStatesPreview(),
      ],
    );
  }
}

class _CustomerDetailHeader extends StatelessWidget {
  const _CustomerDetailHeader({
    required this.onBack,
    required this.onEditCustomer,
    required this.onPayment,
    required this.onCustomerSale,
  });

  final VoidCallback onBack;
  final VoidCallback onEditCustomer;
  final VoidCallback onPayment;
  final VoidCallback onCustomerSale;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton(
          tooltip: 'Back to customers',
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: PageHeader(
            title: 'Customer Details',
            subtitle: 'View customer sales, debt, and payment history.',
            actions: [
              AppButton(
                label: 'Edit Customer',
                icon: Icons.edit_outlined,
                tone: AppButtonTone.secondary,
                onPressed: onEditCustomer,
              ),
              AppButton(
                label: 'Add Payment / فارسمو',
                icon: Icons.payments_outlined,
                tone: AppButtonTone.secondary,
                onPressed: onPayment,
              ),
              AppButton(
                label: 'New Customer Sale',
                icon: Icons.shopping_cart_outlined,
                onPressed: onCustomerSale,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CustomerInfoCard extends StatelessWidget {
  const _CustomerInfoCard({required this.customer});

  final _DetailViewData customer;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: const Color(0xFFDBEAFE),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.person_outline,
                  color: AppTheme.primary,
                  size: 34,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer.name,
                      style: const TextStyle(
                        color: AppTheme.slate900,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      customer.id,
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              customer.isActive
                  ? const AppStatusBadge.active()
                  : const AppStatusBadge(
                      label: 'Inactive',
                      backgroundColor: Color(0xFFE2E8F0),
                      foregroundColor: AppTheme.slate500,
                    ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(height: 1),
          const SizedBox(height: 18),
          _InfoLine(
            icon: Icons.phone_outlined,
            label: 'Phone Number',
            value: customer.phone ?? 'No phone',
          ),
          _InfoLine(
            icon: Icons.notes_outlined,
            label: 'Internal Note',
            value: customer.note,
          ),
          _InfoLine(
            icon: Icons.calendar_month_outlined,
            label: 'Created At',
            value: customer.createdAt,
          ),
          _InfoLine(
            icon: Icons.update_outlined,
            label: 'Updated At',
            value: customer.updatedAt,
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppTheme.slate500, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppTheme.slate500,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    color: AppTheme.slate900,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailSummaryGrid extends StatelessWidget {
  const _DetailSummaryGrid({required this.customer});

  final _DetailViewData customer;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 4,
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: 1.8,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        AppSummaryCard(
          label: 'Total Unpaid Debt',
          value: _formatMoney(customer.totalDebt),
          detail: 'Dynamic later',
          icon: Icons.error_outline,
          accentColor: AppTheme.danger,
        ),
        AppSummaryCard(
          label: 'Total Paid Amount',
          value: _formatMoney(customer.totalPaid),
          detail: 'Account payments',
          icon: Icons.payments_outlined,
          accentColor: const Color(0xFF059669),
        ),
        AppSummaryCard(
          label: 'Sales Count',
          value: '${customer.salesCount}',
          detail: 'Customer sales',
          icon: Icons.receipt_long_outlined,
          accentColor: AppTheme.primary,
        ),
        AppSummaryCard(
          label: 'Last Sale Date',
          value: customer.lastSale,
          detail: 'Most recent sale',
          icon: Icons.calendar_today_outlined,
          accentColor: const Color(0xFFD97706),
        ),
      ],
    );
  }
}

class _CustomerSalesHistoryTable extends StatelessWidget {
  const _CustomerSalesHistoryTable({required this.rows});

  final List<_SaleRow> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const _TableSection(
        title: 'Customer Sales History',
        child: AppEmptyState(
          title: 'No sales for this customer yet',
          message: 'Customer sale records will appear here.',
        ),
      );
    }
    return _TableSection(
      title: 'Customer Sales History',
      child: SizedBox(
        width: 2400,
        child: DataTable(
          columnSpacing: 22,
          headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
          columns: const [
            DataColumn(label: Text('SALE ID')),
            DataColumn(label: Text('PRODUCT')),
            DataColumn(label: Text('QTY'), numeric: true),
            DataColumn(label: Text('UNIT PRICE'), numeric: true),
            DataColumn(label: Text('TOTAL'), numeric: true),
            DataColumn(label: Text('PAID'), numeric: true),
            DataColumn(label: Text('REMAINING'), numeric: true),
            DataColumn(label: Text('PAYMENT STATUS')),
            DataColumn(label: Text('SOLD AT')),
            DataColumn(label: Text('STATUS')),
            DataColumn(label: Text('ACTIONS')),
          ],
          rows: rows.map(_dataRow).toList(),
        ),
      ),
    );
  }

  DataRow _dataRow(_SaleRow row) {
    final cancelled = row.status == 'cancelled';
    final textStyle = cancelled
        ? const TextStyle(
            color: AppTheme.slate500,
            decoration: TextDecoration.lineThrough,
          )
        : null;
    return DataRow(
      color: WidgetStateProperty.resolveWith(
        (_) => cancelled ? const Color(0x33F1F5F9) : Colors.white,
      ),
      cells: [
        DataCell(Text(row.saleId, style: textStyle)),
        DataCell(Text(row.product, style: textStyle)),
        DataCell(Text('${row.quantity}', style: textStyle)),
        DataCell(Text(_formatMoney(row.unitPrice), style: textStyle)),
        DataCell(Text(_formatMoney(row.total), style: textStyle)),
        DataCell(Text(_formatMoney(row.paid), style: textStyle)),
        DataCell(Text(_formatMoney(row.remaining), style: textStyle)),
        DataCell(_PaymentStatusBadge(row.paymentStatus)),
        DataCell(Text(row.soldAt, style: textStyle)),
        DataCell(
          cancelled
              ? const AppStatusBadge.cancelled()
              : const AppStatusBadge.active(),
        ),
        const DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Details',
                style: TextStyle(
                  color: AppTheme.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(width: 12),
              Text(
                'Open Archive',
                style: TextStyle(
                  color: AppTheme.slate500,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PaymentHistoryTable extends StatelessWidget {
  const _PaymentHistoryTable({required this.rows, required this.onVoidPayment});

  final List<_PaymentRow> rows;
  final VoidCallback onVoidPayment;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const _TableSection(
        title: 'Payment History',
        child: AppEmptyState(
          title: 'No payments recorded yet',
          message: 'Payment records will appear here.',
        ),
      );
    }
    return _TableSection(
      title: 'Payment History',
      child: SizedBox(
        width: 1800,
        child: DataTable(
          columnSpacing: 22,
          headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
          columns: const [
            DataColumn(label: Text('PAYMENT ID')),
            DataColumn(label: Text('AMOUNT'), numeric: true),
            DataColumn(label: Text('PAID AT')),
            DataColumn(label: Text('NOTE')),
            DataColumn(label: Text('STATUS')),
            DataColumn(label: Text('VOID REASON')),
            DataColumn(label: Text('ACTIONS')),
          ],
          rows: rows.map(_dataRow).toList(),
        ),
      ),
    );
  }

  DataRow _dataRow(_PaymentRow row) {
    final voided = row.status == 'voided';
    final textStyle = voided
        ? const TextStyle(
            color: AppTheme.slate500,
            decoration: TextDecoration.lineThrough,
          )
        : null;
    return DataRow(
      color: WidgetStateProperty.resolveWith(
        (_) => voided ? const Color(0x33FEF2F2) : Colors.white,
      ),
      cells: [
        DataCell(Text(row.paymentId, style: textStyle)),
        DataCell(Text(_formatMoney(row.amount), style: textStyle)),
        DataCell(Text(row.paidAt, style: textStyle)),
        DataCell(Text(row.note, style: textStyle)),
        DataCell(
          voided
              ? const AppStatusBadge.cancelled()
              : const AppStatusBadge.active(),
        ),
        DataCell(Text(row.voidReason, style: textStyle)),
        DataCell(
          voided
              ? const Text(
                  'Details',
                  style: TextStyle(color: AppTheme.slate500, fontSize: 12),
                )
              : TextButton(
                  onPressed: onVoidPayment,
                  child: const Text('Void Payment (PIN protected)'),
                ),
        ),
      ],
    );
  }
}

class _TableSection extends StatelessWidget {
  const _TableSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              title,
              style: const TextStyle(
                color: AppTheme.slate900,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const Divider(height: 1),
          AppDataTableContainer(child: child),
        ],
      ),
    );
  }
}

class _PaymentStatusBadge extends StatelessWidget {
  const _PaymentStatusBadge(this.status);

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'paid' => const Color(0xFF047857),
      'partial' => const Color(0xFFD97706),
      _ => AppTheme.danger,
    };
    final background = switch (status) {
      'paid' => const Color(0xFFD1FAE5),
      'partial' => const Color(0xFFFFF7ED),
      _ => const Color(0xFFFEE2E2),
    };
    return AppStatusBadge(
      label: status,
      backgroundColor: background,
      foregroundColor: color,
    );
  }
}

class _DetailStatesPreview extends StatelessWidget {
  const _DetailStatesPreview();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: const [
        _SmallState(
          child: AppEmptyState(
            title: 'No sales for this customer yet',
            message: 'Customer sale records will appear here.',
          ),
        ),
        _SmallState(
          child: AppEmptyState(
            title: 'No payments recorded yet',
            message: 'Payment records will appear here.',
          ),
        ),
        _SmallState(
          child: AppLoadingState(message: 'Loading customer details...'),
        ),
        _SmallState(
          child: AppEmptyState(
            title: 'Could not load customer details',
            message: 'A local database error occurred.',
            icon: Icons.storage_outlined,
          ),
        ),
      ],
    );
  }
}

class _SmallState extends StatelessWidget {
  const _SmallState({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      child: Container(decoration: _cardDecoration(), child: child),
    );
  }
}

class _SaleRow {
  const _SaleRow(
    this.saleId,
    this.product,
    this.quantity,
    this.unitPrice,
    this.total,
    this.paid,
    this.remaining,
    this.paymentStatus,
    this.soldAt,
    this.status,
  );

  factory _SaleRow.fromDomain(CustomerSaleHistoryItem sale) {
    return _SaleRow(
      'S-${sale.saleId.toString().padLeft(4, '0')}',
      sale.productNameSnapshot,
      sale.quantity,
      sale.unitPrice,
      sale.total,
      sale.paidAmount,
      sale.remainingAmount,
      sale.paymentStatus,
      _formatDateTime(sale.soldAtMs),
      sale.status,
    );
  }

  final String saleId;
  final String product;
  final int quantity;
  final int unitPrice;
  final int total;
  final int paid;
  final int remaining;
  final String paymentStatus;
  final String soldAt;
  final String status;
}

class _PaymentRow {
  const _PaymentRow(
    this.paymentId,
    this.amount,
    this.paidAt,
    this.note,
    this.status,
    this.voidReason,
  );

  factory _PaymentRow.fromDomain(CustomerPaymentHistoryItem payment) {
    return _PaymentRow(
      'PAY-${payment.paymentId.toString().padLeft(4, '0')}',
      payment.amount,
      _formatDateTime(payment.paidAtMs),
      payment.note ?? '-',
      payment.status,
      payment.voidReason ?? '-',
    );
  }

  final String paymentId;
  final int amount;
  final String paidAt;
  final String note;
  final String status;
  final String voidReason;
}

class _DetailViewData {
  const _DetailViewData({
    required this.id,
    required this.name,
    required this.phone,
    required this.note,
    required this.isActive,
    required this.totalDebt,
    required this.totalPaid,
    required this.salesCount,
    required this.lastSale,
    required this.createdAt,
    required this.updatedAt,
  });

  factory _DetailViewData.fromMock(CustomerDetailMockData customer) {
    return _DetailViewData(
      id: customer.id,
      name: customer.name,
      phone: customer.phone,
      note: customer.note,
      isActive: customer.isActive,
      totalDebt: customer.totalDebt,
      totalPaid: customer.totalPaid,
      salesCount: customer.salesCount,
      lastSale: customer.lastSale,
      createdAt: 'May 1, 2026',
      updatedAt: 'May 4, 2026',
    );
  }

  factory _DetailViewData.fromDetail(CustomerDetail detail) {
    final customer = detail.customer;
    final summary = detail.summary;
    return _DetailViewData(
      id: 'CU-${customer.id.toString().padLeft(5, '0')}',
      name: customer.name,
      phone: customer.phone,
      note: customer.note ?? 'No internal note.',
      isActive: customer.isActive,
      totalDebt: summary.outstandingDebt,
      totalPaid: summary.totalPaid,
      salesCount: summary.salesCount,
      lastSale: summary.lastSaleAtMs == null
          ? 'None'
          : _formatDate(summary.lastSaleAtMs!),
      createdAt: _formatDate(customer.createdAtMs),
      updatedAt: _formatDate(customer.updatedAtMs),
    );
  }

  final String id;
  final String name;
  final String? phone;
  final String note;
  final bool isActive;
  final int totalDebt;
  final int totalPaid;
  final int salesCount;
  final String lastSale;
  final String createdAt;
  final String updatedAt;
}

const _mockSales = [
  _SaleRow(
    'S-CU-001',
    'Milk Pack',
    3,
    95,
    285,
    100,
    185,
    'partial',
    'May 4, 2026 10:02',
    'active',
  ),
  _SaleRow(
    'S-CU-002',
    'Detergent',
    1,
    450,
    450,
    0,
    450,
    'unpaid',
    'May 3, 2026 16:40',
    'active',
  ),
  _SaleRow(
    'S-CU-003',
    'Coca Cola 1L',
    2,
    120,
    240,
    240,
    0,
    'paid',
    'May 2, 2026 11:15',
    'active',
  ),
  _SaleRow(
    'S-CU-004',
    'Bread',
    5,
    15,
    75,
    0,
    75,
    'unpaid',
    'Apr 30, 2026 09:20',
    'cancelled',
  ),
];

const _mockPayments = [
  _PaymentRow(
    'PAY-001',
    2000,
    'May 4, 2026 13:30',
    'Weekly payment',
    'active',
    '-',
  ),
  _PaymentRow(
    'PAY-002',
    1500,
    'May 2, 2026 18:10',
    'Cash payment',
    'active',
    '-',
  ),
  _PaymentRow(
    'PAY-003',
    500,
    'Apr 29, 2026 12:00',
    'Entered by mistake',
    'voided',
    'Wrong customer',
  ),
];

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: AppTheme.slate200),
  );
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

String _formatDate(int utcMs) {
  final date = DateTime.fromMillisecondsSinceEpoch(
    utcMs,
    isUtc: true,
  ).toLocal();
  return '${_monthName(date.month)} ${date.day}, ${date.year}';
}

String _formatDateTime(int utcMs) {
  final date = DateTime.fromMillisecondsSinceEpoch(
    utcMs,
    isUtc: true,
  ).toLocal();
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '${_formatDate(utcMs)} $hour:$minute';
}

String _monthName(int month) {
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
  return months[month - 1];
}
