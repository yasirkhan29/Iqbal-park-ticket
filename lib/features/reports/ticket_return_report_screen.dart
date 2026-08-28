import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/report_export_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/app_enums.dart';
import '../../models/order_line.dart';
import '../../models/order_record.dart';
import '../../providers/app_controller.dart';
import 'report_action_bar.dart';
import 'report_filters.dart';
import 'report_layout.dart';
import 'report_shell_bridge.dart';

/// Lists return lines (negative qty) from Ticket Booking and Food POS.
class TicketReturnReportScreen extends StatefulWidget {
  const TicketReturnReportScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<TicketReturnReportScreen> createState() =>
      _TicketReturnReportScreenState();
}

class _TicketReturnReportScreenState extends State<TicketReturnReportScreen> {
  late ReportFilterState _filters;
  OrderSource? _sourceFilter;

  @override
  void initState() {
    super.initState();
    _filters = ReportFilterState.today();
  }

  List<_ReturnRow> get _rows {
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

    final List<_ReturnRow> rows = <_ReturnRow>[];
    for (final OrderRecord o in widget.controller.allOrders) {
      if (o.createdAt.isBefore(from) || o.createdAt.isAfter(to)) continue;
      if (_filters.branchId != null && o.branchId != _filters.branchId) {
        continue;
      }
      if (_filters.userId != null && o.userId != _filters.userId) continue;
      if (_sourceFilter != null && o.source != _sourceFilter) continue;
      if (_filters.paymentLabel != null &&
          o.paymentMethod.label != _filters.paymentLabel) {
        continue;
      }

      for (final OrderLine line in o.lines) {
        if (line.quantity >= 0) continue;
        if (_filters.categoryId != null &&
            line.categoryId != _filters.categoryId) {
          continue;
        }
        if (_filters.itemId != null && line.itemId != _filters.itemId) {
          continue;
        }
        rows.add(_ReturnRow(order: o, line: line));
      }
    }

    rows.sort(
      (_ReturnRow a, _ReturnRow b) =>
          b.order.createdAt.compareTo(a.order.createdAt),
    );
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final bool showFilters = context.watch<ReportShellBridge>().showFilters;
    final List<_ReturnRow> rows = _rows;
    final int units = rows.fold<int>(
      0,
      (int sum, _ReturnRow r) => sum + r.line.quantity.abs(),
    );
    final double amount = rows.fold<double>(
      0,
      (double sum, _ReturnRow r) => sum + r.line.lineTotal,
    );

    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Ticket Return',
          subtitle:
              'All returned items from Ticket Booking and Food POS (negative qty).',
          icon: Icons.undo_outlined,
        ),
        ReportDateRangeBar(
          filters: _filters,
          onChanged: (ReportFilterState s) => setState(() => _filters = s),
        ),
        if (showFilters) ...<Widget>[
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
          ReportCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: <Widget>[
                Text(
                  'Source:',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppUi.ink(context),
                  ),
                ),
                const SizedBox(width: 12),
                ChoiceChip(
                  label: const Text('All'),
                  selected: _sourceFilter == null,
                  onSelected: (_) => setState(() => _sourceFilter = null),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(OrderSource.ticketBooking.label),
                  selected: _sourceFilter == OrderSource.ticketBooking,
                  onSelected: (_) => setState(
                    () => _sourceFilter = OrderSource.ticketBooking,
                  ),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(OrderSource.foodPos.label),
                  selected: _sourceFilter == OrderSource.foodPos,
                  onSelected: (_) =>
                      setState(() => _sourceFilter = OrderSource.foodPos),
                ),
              ],
            ),
          ),
        ],
        ReportStatsRow(
          items: <ReportStatItem>[
            ReportStatItem(
              label: 'Return Lines',
              value: '${rows.length}',
              icon: Icons.list_alt_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
            ReportStatItem(
              label: 'Units Returned',
              value: '$units',
              icon: Icons.undo_outlined,
              accent: const Color(0xFFF59E0B),
            ),
            ReportStatItem(
              label: 'Return Amount',
              value: 'PKR ${amount.toStringAsFixed(0)}',
              icon: Icons.payments_outlined,
              accent: const Color(0xFFE85D5D),
            ),
          ],
        ),
        ReportActionBar(
          buildDocument: () => _buildDocument(rows, units, amount),
          controller: widget.controller,
          defaultType: 'Return',
          totalAmount: amount.abs(),
          totalTickets: units,
          supportsFilters: true,
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ReportSectionTitle(
                title: 'Returned Items',
                subtitle: rows.isEmpty
                    ? 'No returns in selected filters'
                    : '${rows.length} return line(s)',
              ),
              const SizedBox(height: 12),
              if (rows.isEmpty)
                const ReportEmptyState(
                  message:
                      'Process a return in Ticket Booking / Food POS (minus qty) to see it here.',
                )
              else ...<Widget>[
                const Row(
                  children: <Widget>[
                    ReportTh('Date', flex: 2),
                    ReportTh('Return', flex: 2),
                    ReportTh('Ref Order', flex: 2),
                    ReportTh('Source', flex: 2),
                    ReportTh('User', flex: 2),
                    ReportTh('Item', flex: 3),
                    ReportTh('Price', end: true, flex: 1),
                    ReportTh('Qty', end: true, flex: 1),
                    ReportTh('Amount', end: true, flex: 2),
                  ],
                ),
                Divider(height: 18, color: AppUi.border(context)),
                ...rows.map(_row),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(_ReturnRow r) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          ReportTd(
            flex: 2,
            Text(
              formatDateTimeCompact(r.order.createdAt),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ReportTd(
            flex: 2,
            Text(
              r.order.orderId,
              style: const TextStyle(fontWeight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ReportTd(
            flex: 2,
            Text(
              r.order.refOrderId ?? '—',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ReportTd(flex: 2, Text(r.order.source.label)),
          ReportTd(
            flex: 2,
            Text(
              r.order.userName.isEmpty ? '—' : r.order.userName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          ReportTd(
            flex: 3,
            Text(
              r.line.itemName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ReportTd(
            flex: 1,
            end: true,
            Text(
              r.line.unitPrice.toStringAsFixed(0),
              textAlign: TextAlign.right,
            ),
          ),
          ReportTd(
            flex: 1,
            end: true,
            Text(
              '${r.line.quantity}',
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: Color(0xFFE85D5D),
              ),
            ),
          ),
          ReportTd(
            flex: 2,
            end: true,
            Text(
              'PKR ${r.line.lineTotal.toStringAsFixed(0)}',
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: Color(0xFFE85D5D),
              ),
            ),
          ),
        ],
      ),
    );
  }

  ReportDocument _buildDocument(
    List<_ReturnRow> rows,
    int units,
    double amount,
  ) {
    return ReportDocument(
      title: 'Ticket Return',
      subtitle: _filters.periodLabel,
      stats: <ReportStat>[
        ReportStat('Return Lines', '${rows.length}'),
        ReportStat('Units Returned', '$units'),
        ReportStat('Return Amount', 'PKR ${amount.toStringAsFixed(0)}'),
      ],
      sections: <ReportTableSection>[
        ReportTableSection(
          title: 'Returned Items',
          headers: const <String>[
            'Date',
            'Return',
            'Ref Order',
            'Source',
            'User',
            'Item',
            'Price',
            'Qty',
            'Amount (PKR)',
          ],
          rows: rows
              .map(
                (_ReturnRow r) => <String>[
                  formatDateTimeCompact(r.order.createdAt),
                  r.order.orderId,
                  r.order.refOrderId ?? '',
                  r.order.source.label,
                  r.order.userName,
                  r.line.itemName,
                  r.line.unitPrice.toStringAsFixed(0),
                  '${r.line.quantity}',
                  r.line.lineTotal.toStringAsFixed(0),
                ],
              )
              .toList(),
        ),
      ],
    );
  }
}

class _ReturnRow {
  const _ReturnRow({required this.order, required this.line});

  final OrderRecord order;
  final OrderLine line;
}
