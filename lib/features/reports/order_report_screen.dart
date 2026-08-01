import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/report_export_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/app_enums.dart';
import '../../models/order_line.dart';
import '../../models/order_record.dart';
import '../../providers/app_controller.dart';
import 'report_action_bar.dart';
import 'report_filters.dart';
import 'report_layout.dart';
import 'report_shell_bridge.dart';

/// Order Report – detailed list of every placed order matching the filters.
class OrderReportScreen extends StatefulWidget {
  const OrderReportScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<OrderReportScreen> createState() => _OrderReportScreenState();
}

class _OrderReportScreenState extends State<OrderReportScreen> {
  late ReportFilterState _filters;

  @override
  void initState() {
    super.initState();
    _filters = ReportFilterState(
      from: DateTime.now().subtract(const Duration(days: 7)),
      to: DateTime.now(),
    );
  }

  List<OrderRecord> get _orders {
    final DateTime from =
        DateTime(_filters.from.year, _filters.from.month, _filters.from.day);
    final DateTime to = DateTime(
      _filters.to.year,
      _filters.to.month,
      _filters.to.day,
      23,
      59,
      59,
    );
    return widget.controller.orders.where((OrderRecord o) {
      if (o.createdAt.isBefore(from) || o.createdAt.isAfter(to)) return false;
      if (_filters.branchId != null && o.branchId != _filters.branchId) {
        return false;
      }
      if (_filters.userId != null && o.userId != _filters.userId) return false;
      if (_filters.paymentLabel != null &&
          o.paymentMethod.label != _filters.paymentLabel) {
        return false;
      }
      if (_filters.categoryId != null &&
          !o.lines.any((OrderLine l) => l.categoryId == _filters.categoryId)) {
        return false;
      }
      if (_filters.itemId != null &&
          !o.lines.any((OrderLine l) => l.itemId == _filters.itemId)) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final bool showFilters = context.watch<ReportShellBridge>().showFilters;
    final List<OrderRecord> orders = _orders;
    final double total =
        orders.fold<double>(0, (double a, OrderRecord o) => a + o.total);
    final int tickets =
        orders.fold<int>(0, (int a, OrderRecord o) => a + o.ticketCount);

    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Order Report',
          subtitle: '',
          icon: Icons.receipt_long_outlined,
        ),
        if (showFilters)
          ReportFilterBar(
            filters: _filters,
            onChanged: (ReportFilterState s) => setState(() => _filters = s),
            branches: widget.controller.branches,
            users: widget.controller.users,
            categories: widget.controller.categories,
            items: widget.controller.items,
            paymentLabels:
                PaymentMethod.values.map((PaymentMethod m) => m.label).toList(),
          ),
        ReportStatsRow(
          items: <ReportStatItem>[
            ReportStatItem(
              label: 'Orders',
              value: '${orders.length}',
              icon: Icons.shopping_bag_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
            ReportStatItem(
              label: 'Tickets',
              value: '$tickets',
              icon: Icons.confirmation_number_outlined,
              accent: const Color(0xFFFFB155),
            ),
            ReportStatItem(
              label: 'Total Sales',
              value: 'PKR ${total.toStringAsFixed(0)}',
              icon: Icons.payments_outlined,
              accent: const Color(0xFF2ED47A),
            ),
          ],
        ),
        ReportActionBar(
          buildDocument: _buildDocument,
          controller: widget.controller,
          defaultType: 'Order',
          totalAmount: total,
          totalTickets: tickets,
          supportsFilters: true,
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ReportSectionTitle(
                title: 'Orders',
                subtitle: orders.isEmpty
                    ? 'No matching records'
                    : '${orders.length} records in selected range',
              ),
              const SizedBox(height: 12),
              if (orders.isEmpty)
                const ReportEmptyState(
                  message: 'No orders match the selected filters.',
                )
              else ...<Widget>[
                const Row(
                  children: <Widget>[
                    ReportTh('Order', flex: 2),
                    ReportTh('Date / Time', flex: 3),
                    ReportTh('User', flex: 3),
                    ReportTh('Payment', flex: 2),
                    ReportTh('Tickets', flex: 1),
                    ReportTh('Total', end: true, flex: 2),
                    SizedBox(width: 88),
                  ],
                ),
                Divider(height: 18, color: AppUi.border(context)),
                ...orders.map(_row),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(OrderRecord o) {
    return Column(
      children: <Widget>[
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(left: 8, bottom: 10),
          title: Row(
            children: <Widget>[
              Expanded(
                flex: 2,
                child: Text(
                  o.orderId,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Expanded(flex: 3, child: Text(formatDateTime(o.createdAt))),
              Expanded(flex: 3, child: Text(o.userName)),
              Expanded(flex: 2, child: Text(o.paymentMethod.label)),
              Expanded(flex: 1, child: Text('${o.ticketCount}')),
              Expanded(
                flex: 2,
                child: Text(
                  'PKR ${o.total.toStringAsFixed(0)}',
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              IconButton(
                tooltip: 'Edit order',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit_outlined, size: 18),
                onPressed: () => _editOrder(o),
              ),
              IconButton(
                tooltip: 'Delete order',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: Color(0xFFFF6B6B),
                ),
                onPressed: () => _deleteOrder(o),
              ),
            ],
          ),
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppUi.fill(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: o.lines
                    .map(
                      (OrderLine l) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: <Widget>[
                            Expanded(child: Text(l.itemName)),
                            Text('× ${l.quantity}'),
                            const SizedBox(width: 20),
                            SizedBox(
                              width: 90,
                              child: Text(
                                'PKR ${l.lineTotal.toStringAsFixed(0)}',
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
        Divider(height: 1, color: AppUi.border(context)),
      ],
    );
  }

  ReportDocument _buildDocument() {
    final List<OrderRecord> orders = _orders;
    final double total =
        orders.fold<double>(0, (double a, OrderRecord o) => a + o.total);
    final int tickets =
        orders.fold<int>(0, (int a, OrderRecord o) => a + o.ticketCount);

    return ReportDocument(
      title: 'Order Report',
      subtitle:
          '${formatShortDate(_filters.from)} – ${formatShortDate(_filters.to)}',
      stats: <ReportStat>[
        ReportStat('Orders', '${orders.length}'),
        ReportStat('Tickets', '$tickets'),
        ReportStat('Total', 'PKR ${total.toStringAsFixed(0)}'),
      ],
      sections: <ReportTableSection>[
        ReportTableSection(
          title: 'Orders',
          headers: const <String>[
            'Order',
            'Date / Time',
            'User',
            'Payment',
            'Tickets',
            'Total (PKR)',
          ],
          rows: orders
              .map(
                (OrderRecord o) => <String>[
                  o.orderId,
                  formatDateTime(o.createdAt),
                  o.userName,
                  o.paymentMethod.label,
                  '${o.ticketCount}',
                  o.total.toStringAsFixed(0),
                ],
              )
              .toList(),
        ),
        ReportTableSection(
          title: 'Order Lines',
          headers: const <String>[
            'Order',
            'Item',
            'Qty',
            'Unit (PKR)',
            'Line Total (PKR)',
          ],
          rows: <List<String>>[
            for (final OrderRecord o in orders)
              for (final OrderLine l in o.lines)
                <String>[
                  o.orderId,
                  l.itemName,
                  '${l.quantity}',
                  l.unitPrice.toStringAsFixed(0),
                  l.lineTotal.toStringAsFixed(0),
                ],
          ],
        ),
      ],
    );
  }

  Future<void> _deleteOrder(OrderRecord o) async {
    final bool? confirmed = await showGlassConfirmDialog(
      context,
      title: 'Delete order?',
      message:
          'Order ${o.orderId} (PKR ${o.total.toStringAsFixed(0)}) will be permanently removed.',
      confirmLabel: 'Delete',
      destructive: true,
      icon: Icons.delete_outline,
    );
    if (confirmed != true) return;
    widget.controller.deleteOrder(o.orderId);
    if (mounted) {
      showGlassSnackBar(context, 'Order ${o.orderId} deleted.');
    }
  }

  Future<void> _editOrder(OrderRecord o) async {
    PaymentMethod payment = o.paymentMethod;
    final Map<String, int> quantities = <String, int>{
      for (final OrderLine l in o.lines) l.itemId: l.quantity,
    };

    final bool? saved = await showGlassDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx,
              void Function(void Function()) setDialogState) {
            return GlassPane(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        'Edit ${o.orderId}',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppUi.ink(ctx),
                        ),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<PaymentMethod>(
                        value: payment,
                        decoration: InputDecoration(
                          labelText: 'Payment Method',
                          filled: true,
                          fillColor: AppUi.fill(ctx),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(color: AppUi.border(ctx)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide:
                                const BorderSide(color: Color(0xFF2ED47A)),
                          ),
                          isDense: true,
                        ),
                        dropdownColor: const Color(0xFF29505A),
                        items: PaymentMethod.values
                            .map(
                              (PaymentMethod m) =>
                                  DropdownMenuItem<PaymentMethod>(
                                value: m,
                                child: Text(m.label),
                              ),
                            )
                            .toList(),
                        onChanged: (PaymentMethod? v) {
                          if (v != null) setDialogState(() => payment = v);
                        },
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Items',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppUi.ink(ctx),
                        ),
                      ),
                      const SizedBox(height: 4),
                      ...o.lines.map((OrderLine l) {
                        final int qty = quantities[l.itemId] ?? 0;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  l.itemName,
                                  style: TextStyle(color: AppUi.ink(ctx)),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  Icons.remove_circle_outline,
                                  size: 20,
                                  color: AppUi.ink(ctx),
                                ),
                                onPressed: qty > 0
                                    ? () => setDialogState(
                                          () => quantities[l.itemId] = qty - 1,
                                        )
                                    : null,
                              ),
                              SizedBox(
                                width: 28,
                                child: Text(
                                  '$qty',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppUi.ink(ctx),
                                  ),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  Icons.add_circle_outline,
                                  size: 20,
                                  color: AppUi.ink(ctx),
                                ),
                                onPressed: () => setDialogState(
                                  () => quantities[l.itemId] = qty + 1,
                                ),
                              ),
                              SizedBox(
                                width: 80,
                                child: Text(
                                  'PKR ${(l.unitPrice * qty).toStringAsFixed(0)}',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(color: AppUi.ink(ctx)),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 18),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: GlassButton(
                              label: 'Cancel',
                              expand: true,
                              tone: GlassButtonTone.secondary,
                              onPressed: () => Navigator.of(ctx).pop(false),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: GlassButton(
                              label: 'Save Changes',
                              expand: true,
                              onPressed: () {
                                if (quantities.values
                                    .every((int q) => q == 0)) {
                                  showGlassSnackBar(
                                    ctx,
                                    'All quantities are zero. Use Delete to remove the order instead.',
                                    error: true,
                                  );
                                  return;
                                }
                                Navigator.of(ctx).pop(true);
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (saved != true) return;
    widget.controller.updateOrder(
      orderId: o.orderId,
      paymentMethod: payment,
      lineQuantities: quantities,
    );
    if (mounted) {
      showGlassSnackBar(context, 'Order ${o.orderId} updated.');
    }
  }
}
