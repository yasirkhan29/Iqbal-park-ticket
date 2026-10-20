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

/// Order Report - detailed list of every placed order matching the filters.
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
    return widget.controller.allOrders.where((OrderRecord o) {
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
      if (!_filters.matchesSource(o.source)) return false;
      return true;
    }).toList();
  }

  /// Gross (ticket face value) - Discount - Returns = Net Sales.
  _OrderSalesTotals _totalsFor(List<OrderRecord> orders) {
    double gross = 0;
    double discount = 0;
    double returns = 0;
    int returnOrders = 0;
    int returnUnits = 0;
    int saleTickets = 0;

    for (final OrderRecord o in orders) {
      if (o.isReturnOrder) {
        returns += o.total.abs();
        returnOrders++;
        returnUnits += o.returnedUnitCount;
        continue;
      }

      for (final OrderLine l in o.lines) {
        if (l.quantity > 0) {
          gross += l.lineTotal;
          saleTickets += l.quantity;
        } else if (l.quantity < 0) {
          returns += l.lineTotal.abs();
          returnUnits += l.quantity.abs();
        }
      }
      discount += o.discount;
    }

    return _OrderSalesTotals(
      grossSales: gross,
      discount: discount,
      returns: returns,
      netSales: gross - discount - returns,
      returnOrders: returnOrders,
      returnUnits: returnUnits,
      saleTickets: saleTickets,
      orderCount: orders.length,
    );
  }

  double _orderGross(OrderRecord o) {
    if (o.isReturnOrder) return 0;
    return o.lines
        .where((OrderLine l) => l.quantity > 0)
        .fold<double>(0, (double s, OrderLine l) => s + l.lineTotal);
  }

  @override
  Widget build(BuildContext context) {
    final bool showFilters = context.watch<ReportShellBridge>().showFilters;
    final List<OrderRecord> orders = _orders;
    final _OrderSalesTotals t = _totalsFor(orders);
    final List<OrderRecord> onlineOrders =
        orders.where((OrderRecord o) => !o.isOfflineSale).toList();
    final List<OrderRecord> offlineOrders =
        orders.where((OrderRecord o) => o.isOfflineSale).toList();
    final _OrderSalesTotals onlineT = _totalsFor(onlineOrders);
    final _OrderSalesTotals offlineT = _totalsFor(offlineOrders);

    return ReportPageBody(
      children: <Widget>[
        ReportPageHeader(
          title: _filters.source == null
              ? 'Order Report'
              : 'Order Report — ${_filters.sourceScopeLabel}',
          subtitle:
              'Gross sales - Discount - Returns = Net sales (cash kept). '
              'Filter Ticket or Food; print uses the same list.',
          icon: Icons.receipt_long_outlined,
        ),
        ReportDateRangeBar(
          filters: _filters,
          onChanged: (ReportFilterState s) => setState(() => _filters = s),
        ),
        ReportSourceFilterBar(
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
              label: 'Gross Sales',
              value: 'PKR ${t.grossSales.toStringAsFixed(0)}',
              icon: Icons.point_of_sale_outlined,
              accent: const Color(0xFFAF7CFF),
            ),
            ReportStatItem(
              label: 'Discount',
              value: 'PKR ${t.discount.toStringAsFixed(0)}',
              icon: Icons.local_offer_outlined,
              accent: const Color(0xFFE85D5D),
            ),
            ReportStatItem(
              label: 'Returns',
              value: 'PKR ${t.returns.toStringAsFixed(0)}',
              icon: Icons.undo_outlined,
              accent: const Color(0xFFFFB155),
            ),
            ReportStatItem(
              label: 'Net Sales',
              value: 'PKR ${t.netSales.toStringAsFixed(0)}',
              icon: Icons.payments_outlined,
              accent: const Color(0xFF2ED47A),
            ),
          ],
        ),
        _salesBreakdownCard(
          context,
          t,
          onlineT,
          offlineT,
          hasOffline: offlineOrders.isNotEmpty,
        ),
        ReportActionBar(
          buildDocument: _buildDocument,
          controller: widget.controller,
          defaultType: _filters.source?.label ?? 'Order',
          totalAmount: t.netSales,
          totalTickets: t.saleTickets - t.returnUnits,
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
                    : offlineOrders.isEmpty
                        ? '${orders.length} records · Online ${onlineOrders.length} · Returns ${t.returnOrders}'
                        : '${orders.length} records · Online ${onlineOrders.length} · Offline ${offlineOrders.length} · Returns ${t.returnOrders}',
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
                    ReportTh('Source', flex: 2),
                    ReportTh('Mode', flex: 1),
                    ReportTh('Date / Time', flex: 2),
                    ReportTh('User', flex: 2),
                    ReportTh('Tickets', flex: 1),
                    ReportTh('Gross', end: true, flex: 1),
                    ReportTh('Disc.', end: true, flex: 1),
                    ReportTh('Net', end: true, flex: 1),
                    SizedBox(width: 36),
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

  Widget _salesBreakdownCard(
    BuildContext context,
    _OrderSalesTotals t,
    _OrderSalesTotals onlineT,
    _OrderSalesTotals offlineT, {
    required bool hasOffline,
  }) {
    return ReportCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const ReportSectionTitle(
            title: 'Sales Reconciliation',
            subtitle: 'Sale - Discount - Sale Return = Net Sales',
          ),
          const SizedBox(height: 10),
          Text(
            'PKR ${t.grossSales.toStringAsFixed(0)}  -  '
            'PKR ${t.discount.toStringAsFixed(0)}  -  '
            'PKR ${t.returns.toStringAsFixed(0)}  =  '
            'PKR ${t.netSales.toStringAsFixed(0)}',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: AppUi.ink(context),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              _miniStat(
                context,
                'Orders',
                '${t.orderCount}',
                Icons.shopping_bag_outlined,
                const Color(0xFFAF7CFF),
              ),
              _miniStat(
                context,
                'Tickets sold',
                '${t.saleTickets}',
                Icons.confirmation_number_outlined,
                const Color(0xFF5CD6FF),
              ),
              _miniStat(
                context,
                'Return orders',
                '${t.returnOrders} (${t.returnUnits} tix)',
                Icons.undo_outlined,
                const Color(0xFFFFB155),
              ),
              _miniStat(
                context,
                'Online net',
                'PKR ${onlineT.netSales.toStringAsFixed(0)}',
                Icons.cloud_done_outlined,
                const Color(0xFF5CD6FF),
              ),
              if (hasOffline)
                _miniStat(
                  context,
                  'Offline net',
                  'PKR ${offlineT.netSales.toStringAsFixed(0)}',
                  Icons.cloud_off_outlined,
                  const Color(0xFFFFB155),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniStat(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color accent,
  ) {
    return Container(
      width: 160,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: alpha(accent, 0.10),
        border: Border.all(color: alpha(accent, 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppUi.muted(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(OrderRecord o) {
    return _ExpandableOrderRow(
      order: o,
      gross: _orderGross(o),
      onReturn: () => _openReturnDialog(o),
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
    final _OrderSalesTotals t = _totalsFor(orders);
    final List<OrderRecord> onlineOrders =
        orders.where((OrderRecord o) => !o.isOfflineSale).toList();
    final List<OrderRecord> offlineOrders =
        orders.where((OrderRecord o) => o.isOfflineSale).toList();
    final _OrderSalesTotals onlineT = _totalsFor(onlineOrders);
    final _OrderSalesTotals offlineT = _totalsFor(offlineOrders);

    return ReportDocument(
      title: _filters.source == null
          ? 'Order Report'
          : 'Order Report — ${_filters.sourceScopeLabel}',
      subtitle: '${_filters.periodLabel} · ${_filters.sourceScopeLabel}${_filters.userScopeSuffix}',
      stats: <ReportStat>[
        ReportStat('Orders', '${t.orderCount}'),
        ReportStat('Tickets sold', '${t.saleTickets}'),
        ReportStat('Gross Sales', 'PKR ${t.grossSales.toStringAsFixed(0)}'),
        ReportStat('Discount', 'PKR ${t.discount.toStringAsFixed(0)}'),
        ReportStat('Returns', 'PKR ${t.returns.toStringAsFixed(0)}'),
        ReportStat(
          'Return orders',
          '${t.returnOrders} (${t.returnUnits} tix)',
        ),
        ReportStat('Net Sales', 'PKR ${t.netSales.toStringAsFixed(0)}'),
        ReportStat('Online Net', 'PKR ${onlineT.netSales.toStringAsFixed(0)}'),
        if (offlineOrders.isNotEmpty)
          ReportStat(
            'Offline Net',
            'PKR ${offlineT.netSales.toStringAsFixed(0)}',
          ),
      ],
      sections: <ReportTableSection>[
        ReportTableSection(
          title: 'Sales Reconciliation',
          headers: const <String>['Metric', 'Amount (PKR)'],
          rows: <List<String>>[
            <String>['Gross Sales', t.grossSales.toStringAsFixed(0)],
            <String>['Discount', t.discount.toStringAsFixed(0)],
            <String>['Sale Returns', t.returns.toStringAsFixed(0)],
            <String>[
              'Net Sales (Gross - Discount - Returns)',
              t.netSales.toStringAsFixed(0),
            ],
          ],
        ),
        if (offlineOrders.isNotEmpty)
          ReportTableSection(
            title: 'Online vs Offline (Net)',
            headers: const <String>['Mode', 'Orders', 'Net (PKR)'],
            rows: <List<String>>[
              <String>[
                'Online',
                '${onlineOrders.length}',
                onlineT.netSales.toStringAsFixed(0),
              ],
              <String>[
                'Offline',
                '${offlineOrders.length}',
                offlineT.netSales.toStringAsFixed(0),
              ],
            ],
          ),
        ReportTableSection(
          title: 'Orders',
          headers: const <String>[
            'Order',
            'Source',
            'Mode',
            'Date / Time',
            'User',
            'Tickets',
            'Gross (PKR)',
            'Discount (PKR)',
            'Net (PKR)',
          ],
          rows: orders
              .map(
                (OrderRecord o) => <String>[
                  o.orderId,
                  o.source.label,
                  o.isReturnOrder ? 'Return' : o.connectivityLabel,
                  formatDateTime(o.createdAt),
                  o.userName,
                  '${o.netUnitCount}',
                  o.isReturnOrder ? '0' : _orderGross(o).toStringAsFixed(0),
                  o.discount.toStringAsFixed(0),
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

class _OrderSalesTotals {
  const _OrderSalesTotals({
    required this.grossSales,
    required this.discount,
    required this.returns,
    required this.netSales,
    required this.returnOrders,
    required this.returnUnits,
    required this.saleTickets,
    required this.orderCount,
  });

  final double grossSales;
  final double discount;
  final double returns;
  final double netSales;
  final int returnOrders;
  final int returnUnits;
  final int saleTickets;
  final int orderCount;
}

class _ExpandableOrderRow extends StatefulWidget {
  const _ExpandableOrderRow({
    required this.order,
    required this.gross,
    required this.onReturn,
  });

  final OrderRecord order;
  final double gross;
  final VoidCallback onReturn;

  @override
  State<_ExpandableOrderRow> createState() => _ExpandableOrderRowState();
}

class _ExpandableOrderRowState extends State<_ExpandableOrderRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final OrderRecord o = widget.order;
    final bool isReturn = o.isReturnOrder;
    final Color? modeColor = o.isOfflineSale
        ? const Color(0xFFFFB155)
        : const Color(0xFF5CD6FF);
    final Color? accent =
        isReturn || o.hasReturnLines ? const Color(0xFFE85D5D) : null;
    final String modeLabel =
        isReturn ? 'Return' : o.connectivityLabel;
    final String grossLabel =
        isReturn ? '-' : 'PKR ${widget.gross.toStringAsFixed(0)}';
    final String discLabel =
        o.discount > 0 ? 'PKR ${o.discount.toStringAsFixed(0)}' : '-';
    final String ticketsLabel = isReturn
        ? '-${o.returnedUnitCount}'
        : '${o.netUnitCount}';

    return Column(
      children: <Widget>[
        InkWell(
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: <Widget>[
                ReportTd(
                  Text(
                    o.orderId,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                  flex: 2,
                ),
                ReportTd(
                  Text(
                    o.source.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  flex: 2,
                ),
                ReportTd(
                  Text(
                    modeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: isReturn
                          ? const Color(0xFFE85D5D)
                          : modeColor,
                    ),
                  ),
                ),
                ReportTd(
                  Text(
                    formatDateTime(o.createdAt),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  flex: 2,
                ),
                ReportTd(
                  Text(
                    o.userName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  flex: 2,
                ),
                ReportTd(
                  Text(
                    ticketsLabel,
                    maxLines: 1,
                    style: TextStyle(
                      fontWeight: isReturn ? FontWeight.w800 : null,
                      color: accent,
                    ),
                  ),
                ),
                ReportTd(
                  Text(
                    grossLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: isReturn ? AppUi.muted(context) : null,
                    ),
                  ),
                  end: true,
                ),
                ReportTd(
                  Text(
                    discLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: o.discount > 0
                          ? const Color(0xFFE85D5D)
                          : AppUi.muted(context),
                    ),
                  ),
                  end: true,
                ),
                ReportTd(
                  Text(
                    'PKR ${o.total.toStringAsFixed(0)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                  end: true,
                ),
                SizedBox(
                  width: 36,
                  child: Icon(
                    _open ? Icons.expand_less : Icons.expand_more,
                    size: 22,
                    color: AppUi.muted(context),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 10, right: 8),
            child: Container(
              width: double.infinity,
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
                          Text('x ${l.quantity}'),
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
                  if (isReturn) ...<Widget>[
                    const SizedBox(height: 6),
                    _metaRow(
                      'Return amount',
                      'PKR ${o.total.abs().toStringAsFixed(0)}',
                      const Color(0xFFE85D5D),
                    ),
                    if (o.refOrderId != null && o.refOrderId!.isNotEmpty)
                      _metaRow(
                        'Original order',
                        o.refOrderId!,
                        AppUi.muted(context),
                      ),
                  ] else ...<Widget>[
                    const SizedBox(height: 6),
                    _metaRow(
                      'Gross',
                      'PKR ${widget.gross.toStringAsFixed(0)}',
                      null,
                    ),
                    if (o.discount > 0)
                      _metaRow(
                        'Discount',
                        '- PKR ${o.discount.toStringAsFixed(0)}',
                        const Color(0xFFE85D5D),
                      ),
                    _metaRow(
                      'Net',
                      'PKR ${o.total.toStringAsFixed(0)}',
                      const Color(0xFF2ED47A),
                    ),
                    if (o.lines.any((OrderLine l) => l.quantity > 0)) ...<Widget>[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: GlassButton(
                          label: 'Return',
                          icon: Icons.undo_outlined,
                          tone: GlassButtonTone.danger,
                          onPressed: widget.onReturn,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        Divider(height: 1, color: AppUi.border(context)),
      ],
    );
  }

  Widget _metaRow(String label, String value, Color? color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
