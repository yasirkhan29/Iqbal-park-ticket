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
import '../order/order_return_dialog.dart';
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
    _filters = ReportFilterState.today();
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
        orders.fold<int>(0, (int a, OrderRecord o) => a + o.netUnitCount);
    final List<OrderRecord> onlineOrders =
        orders.where((OrderRecord o) => !o.isOfflineSale).toList();
    final List<OrderRecord> offlineOrders =
        orders.where((OrderRecord o) => o.isOfflineSale).toList();
    final double onlineTotal = onlineOrders.fold<double>(
      0,
      (double a, OrderRecord o) => a + o.total,
    );
    final double offlineTotal = offlineOrders.fold<double>(
      0,
      (double a, OrderRecord o) => a + o.total,
    );

    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Order Report',
          subtitle: 'Sale report with Online vs Offline split',
          icon: Icons.receipt_long_outlined,
        ),
        ReportDateRangeBar(
          filters: _filters,
          onChanged: (ReportFilterState s) => setState(() => _filters = s),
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
              accent: const Color(0xFFAF7CFF),
            ),
            ReportStatItem(
              label: 'Online Sales',
              value: 'PKR ${onlineTotal.toStringAsFixed(0)}',
              icon: Icons.cloud_done_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
            ReportStatItem(
              label: 'Offline Sales',
              value: 'PKR ${offlineTotal.toStringAsFixed(0)}',
              icon: Icons.cloud_off_outlined,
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
                    : '${orders.length} records · Online ${onlineOrders.length} · Offline ${offlineOrders.length}',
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
                    ReportTh('Mode', flex: 1),
                    ReportTh('Date / Time', flex: 3),
                    ReportTh('User', flex: 2),
                    ReportTh('Payment', flex: 2),
                    ReportTh('Tickets', flex: 1),
                    ReportTh('Total', end: true, flex: 2),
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
    final Color? modeColor = o.isOfflineSale
        ? const Color(0xFFFFB155)
        : const Color(0xFF5CD6FF);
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
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: o.hasReturnLines
                        ? const Color(0xFFE85D5D)
                        : null,
                  ),
                ),
              ),
              Expanded(
                flex: 1,
                child: Text(
                  o.connectivityLabel,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: modeColor,
                  ),
                ),
              ),
              Expanded(flex: 3, child: Text(formatDateTime(o.createdAt))),
              Expanded(flex: 2, child: Text(o.userName)),
              Expanded(flex: 2, child: Text(o.paymentMethod.label)),
              Expanded(
                flex: 1,
                child: Text(
                  '${o.netUnitCount}',
                  style: TextStyle(
                    fontWeight: o.hasReturnLines ? FontWeight.w800 : null,
                    color: o.hasReturnLines
                        ? const Color(0xFFE85D5D)
                        : null,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  'PKR ${o.total.toStringAsFixed(0)}',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: o.hasReturnLines
                        ? const Color(0xFFE85D5D)
                        : null,
                  ),
                ),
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
                children: <Widget>[
                  ...o.lines.map(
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
                  ),
                  if (!o.isReturnOrder &&
                      o.lines.any((OrderLine l) => l.quantity > 0)) ...<Widget>[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: GlassButton(
                        label: 'Return',
                        icon: Icons.undo_outlined,
                        tone: GlassButtonTone.danger,
                        onPressed: () => _openReturnDialog(o),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        Divider(height: 1, color: AppUi.border(context)),
      ],
    );
  }

  Future<void> _openReturnDialog(OrderRecord order) async {
    final OrderRecord? ret = await showOrderReturnDialog(
      context: context,
      controller: widget.controller,
      order: order,
    );
    if (!mounted || ret == null) return;
    setState(() {});
    showGlassSnackBar(
      context,
      'Return saved (${ret.orderId}). Amount PKR ${ret.total.toStringAsFixed(0)}',
    );
  }

  ReportDocument _buildDocument() {
    final List<OrderRecord> orders = _orders;
    final double total =
        orders.fold<double>(0, (double a, OrderRecord o) => a + o.total);
    final int tickets =
        orders.fold<int>(0, (int a, OrderRecord o) => a + o.netUnitCount);
    final List<OrderRecord> onlineOrders =
        orders.where((OrderRecord o) => !o.isOfflineSale).toList();
    final List<OrderRecord> offlineOrders =
        orders.where((OrderRecord o) => o.isOfflineSale).toList();
    final double onlineTotal = onlineOrders.fold<double>(
      0,
      (double a, OrderRecord o) => a + o.total,
    );
    final double offlineTotal = offlineOrders.fold<double>(
      0,
      (double a, OrderRecord o) => a + o.total,
    );

    return ReportDocument(
      title: 'Order Report',
      subtitle: _filters.periodLabel,
      stats: <ReportStat>[
        ReportStat('Orders', '${orders.length}'),
        ReportStat('Tickets', '$tickets'),
        ReportStat('Total', 'PKR ${total.toStringAsFixed(0)}'),
        ReportStat('Online Sales', 'PKR ${onlineTotal.toStringAsFixed(0)}'),
        ReportStat('Offline Sales', 'PKR ${offlineTotal.toStringAsFixed(0)}'),
        ReportStat(
          'Online − Offline',
          'PKR ${(onlineTotal - offlineTotal).toStringAsFixed(0)}',
        ),
      ],
      sections: <ReportTableSection>[
        ReportTableSection(
          title: 'Online vs Offline',
          headers: const <String>['Mode', 'Orders', 'Total (PKR)'],
          rows: <List<String>>[
            <String>[
              'Online',
              '${onlineOrders.length}',
              onlineTotal.toStringAsFixed(0),
            ],
            <String>[
              'Offline',
              '${offlineOrders.length}',
              offlineTotal.toStringAsFixed(0),
            ],
          ],
        ),
        ReportTableSection(
          title: 'Orders',
          headers: const <String>[
            'Order',
            'Mode',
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
                  o.connectivityLabel,
                  formatDateTime(o.createdAt),
                  o.userName,
                  o.paymentMethod.label,
                  '${o.netUnitCount}',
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
}
