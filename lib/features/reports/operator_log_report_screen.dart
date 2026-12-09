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

/// Per till operator / machine history: every item sold (and returned) with
/// time, plus a per-operator summary with first and last entry.
class OperatorLogReportScreen extends StatefulWidget {
  const OperatorLogReportScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<OperatorLogReportScreen> createState() =>
      _OperatorLogReportScreenState();
}

class _OperatorLogReportScreenState extends State<OperatorLogReportScreen> {
  late ReportFilterState _filters;

  /// Machine (PC name) filter; `null` = all machines.
  String? _device;

  @override
  void initState() {
    super.initState();
    // Last 7 days so "last night" entries show without changing dates.
    _filters = ReportFilterState.last7Days();
  }

  static String _operatorOf(OrderRecord o) =>
      o.userName.trim().isEmpty ? (o.userId.isEmpty ? '—' : o.userId) : o.userName;

  static String _deviceOf(OrderRecord o) =>
      o.deviceName.trim().isEmpty ? '—' : o.deviceName;

  /// Orders in range matching every filter except the machine filter.
  List<OrderRecord> get _ordersInRange {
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
      if (!_filters.matchesSource(o.source)) return false;
      if (_filters.paymentLabel != null &&
          o.paymentMethod.label != _filters.paymentLabel) {
        return false;
      }
      return true;
    }).toList();
  }

  List<_LogRow> _rowsFor(List<OrderRecord> orders) {
    final List<_LogRow> rows = <_LogRow>[];
    for (final OrderRecord o in orders) {
      if (_device != null && _deviceOf(o) != _device) continue;
      for (final OrderLine line in o.lines) {
        if (_filters.categoryId != null &&
            line.categoryId != _filters.categoryId) {
          continue;
        }
        if (_filters.itemId != null && line.itemId != _filters.itemId) {
          continue;
        }
        rows.add(_LogRow(order: o, line: line));
      }
    }
    rows.sort(
      (_LogRow a, _LogRow b) => b.order.createdAt.compareTo(a.order.createdAt),
    );
    return rows;
  }

  List<_OperatorSummary> _summaries(List<_LogRow> rows) {
    final Map<String, _OperatorSummary> byOperator =
        <String, _OperatorSummary>{};
    final Map<String, Set<String>> ordersByOperator = <String, Set<String>>{};
    for (final _LogRow r in rows) {
      final String key =
          r.order.userId.isNotEmpty ? r.order.userId : _operatorOf(r.order);
      final _OperatorSummary s = byOperator.putIfAbsent(
        key,
        () => _OperatorSummary(
          userId: r.order.userId,
          name: _operatorOf(r.order),
          first: r.order.createdAt,
          last: r.order.createdAt,
        ),
      );
      ordersByOperator.putIfAbsent(key, () => <String>{}).add(r.order.orderId);
      s.devices.add(_deviceOf(r.order));
      s.units += r.line.quantity;
      s.amount += r.line.lineTotal;
      if (r.order.createdAt.isBefore(s.first)) s.first = r.order.createdAt;
      if (r.order.createdAt.isAfter(s.last)) s.last = r.order.createdAt;
    }
    for (final MapEntry<String, _OperatorSummary> e in byOperator.entries) {
      e.value.orders = ordersByOperator[e.key]?.length ?? 0;
    }
    final List<_OperatorSummary> list = byOperator.values.toList()
      ..sort(
        (_OperatorSummary a, _OperatorSummary b) => b.last.compareTo(a.last),
      );
    return list;
  }

  void _focusOperator(_OperatorSummary s) {
    if (s.userId.isEmpty) return;
    setState(() {
      final ReportFilterState next = _filters.copy();
      final bool same = next.userId == s.userId;
      next.userId = same ? null : s.userId;
      next.userName = same ? null : s.name;
      _filters = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool showFilters = context.watch<ReportShellBridge>().showFilters;
    final List<OrderRecord> inRange = _ordersInRange;
    final List<String> devices = inRange.map(_deviceOf).toSet().toList()
      ..sort();
    if (_device != null && !devices.contains(_device)) devices.add(_device!);
    final List<_LogRow> rows = _rowsFor(inRange);
    final List<_OperatorSummary> summaries = _summaries(rows);
    final int units =
        rows.fold<int>(0, (int sum, _LogRow r) => sum + r.line.quantity);
    final double amount =
        rows.fold<double>(0, (double sum, _LogRow r) => sum + r.line.lineTotal);

    return ReportPageBody(
      children: <Widget>[
        ReportPageHeader(
          title: 'Operator Log',
          subtitle:
              'Every item each till operator punched, with time and machine. '
              'Tap an operator to see only their history.',
          icon: Icons.manage_search_outlined,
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
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: DropdownButtonFormField<String?>(
            value: _device,
            decoration: InputDecoration(
              labelText: 'Machine (till PC)',
              filled: true,
              fillColor: AppUi.fillStrong(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            items: <DropdownMenuItem<String?>>[
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('All machines'),
              ),
              ...devices.map(
                (String d) => DropdownMenuItem<String?>(
                  value: d,
                  child: Text(d == '—' ? 'Unknown (older entries)' : d),
                ),
              ),
            ],
            onChanged: (String? v) => setState(() => _device = v),
          ),
        ),
        ReportStatsRow(
          items: <ReportStatItem>[
            ReportStatItem(
              label: 'Operators',
              value: '${summaries.length}',
              icon: Icons.badge_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
            ReportStatItem(
              label: 'Item Lines',
              value: '${rows.length}',
              icon: Icons.list_alt_outlined,
              accent: const Color(0xFFAF7CFF),
            ),
            ReportStatItem(
              label: 'Net Units',
              value: '$units',
              icon: Icons.confirmation_number_outlined,
              accent: const Color(0xFFF59E0B),
            ),
            ReportStatItem(
              label: 'Net Amount',
              value: 'PKR ${amount.toStringAsFixed(0)}',
              icon: Icons.payments_outlined,
              accent: const Color(0xFF2ED47A),
            ),
          ],
        ),
        ReportActionBar(
          buildDocument: () =>
              _buildDocument(rows, summaries, units, amount),
          controller: widget.controller,
          defaultType: 'Operator Log',
          totalAmount: amount,
          totalTickets: units < 0 ? 0 : units,
          supportsFilters: true,
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ReportSectionTitle(
                title: 'Per Operator',
                subtitle: _filters.userId == null
                    ? 'Tap a row to see only that operator'
                    : 'Showing ${_filters.userName ?? _filters.userId} — tap again for all',
              ),
              const SizedBox(height: 12),
              if (summaries.isEmpty)
                const ReportEmptyState(
                  message: 'No entries in the selected dates / filters.',
                )
              else ...<Widget>[
                const Row(
                  children: <Widget>[
                    ReportTh('Operator', flex: 3),
                    ReportTh('Machine', flex: 3),
                    ReportTh('Orders', end: true, flex: 1),
                    ReportTh('Units', end: true, flex: 1),
                    ReportTh('Amount', end: true, flex: 2),
                    ReportTh('First Entry', flex: 2),
                    ReportTh('Last Entry', flex: 2),
                  ],
                ),
                Divider(height: 18, color: AppUi.border(context)),
                ...summaries.map(_summaryRow),
              ],
            ],
          ),
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ReportSectionTitle(
                title: 'Item Log',
                subtitle: rows.isEmpty
                    ? 'No items in selected filters'
                    : '${rows.length} line(s), newest first',
              ),
              const SizedBox(height: 12),
              if (rows.isEmpty)
                const ReportEmptyState(
                  message: 'Punch a ticket or food order to see it here.',
                )
              else ...<Widget>[
                const Row(
                  children: <Widget>[
                    ReportTh('Time', flex: 2),
                    ReportTh('Operator', flex: 2),
                    ReportTh('Machine', flex: 2),
                    ReportTh('Order', flex: 2),
                    ReportTh('Source', flex: 2),
                    ReportTh('Item', flex: 3),
                    ReportTh('Qty', end: true, flex: 1),
                    ReportTh('Amount', end: true, flex: 2),
                  ],
                ),
                Divider(height: 18, color: AppUi.border(context)),
                ...rows.map(_logRow),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _summaryRow(_OperatorSummary s) {
    final bool selected =
        _filters.userId != null && _filters.userId == s.userId;
    return InkWell(
      onTap: s.userId.isEmpty ? null : () => _focusOperator(s),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: selected
            ? BoxDecoration(
                color: alpha(const Color(0xFF5CD6FF), 0.12),
                borderRadius: BorderRadius.circular(8),
              )
            : null,
        child: Row(
          children: <Widget>[
            ReportTd(
              flex: 3,
              Text(
                s.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            ReportTd(
              flex: 3,
              Text(
                s.devices.join(', '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ReportTd(
              flex: 1,
              end: true,
              Text('${s.orders}', textAlign: TextAlign.right),
            ),
            ReportTd(
              flex: 1,
              end: true,
              Text('${s.units}', textAlign: TextAlign.right),
            ),
            ReportTd(
              flex: 2,
              end: true,
              Text(
                'PKR ${s.amount.toStringAsFixed(0)}',
                textAlign: TextAlign.right,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            ReportTd(
              flex: 2,
              Text(
                formatDateTimeCompact(s.first),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ReportTd(
              flex: 2,
              Text(
                formatDateTimeCompact(s.last),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _logRow(_LogRow r) {
    final bool isReturn = r.line.quantity < 0;
    const Color returnColor = Color(0xFFE85D5D);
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
              _operatorOf(r.order),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          ReportTd(
            flex: 2,
            Text(
              _deviceOf(r.order),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ReportTd(
            flex: 2,
            Text(
              r.order.orderId,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ReportTd(flex: 2, Text(r.order.source.label)),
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
              '${r.line.quantity}',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: isReturn ? returnColor : null,
              ),
            ),
          ),
          ReportTd(
            flex: 2,
            end: true,
            Text(
              'PKR ${r.line.lineTotal.toStringAsFixed(0)}',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: isReturn ? returnColor : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  ReportDocument _buildDocument(
    List<_LogRow> rows,
    List<_OperatorSummary> summaries,
    int units,
    double amount,
  ) {
    final String deviceSuffix = _device == null ? '' : ' · Machine: $_device';
    return ReportDocument(
      title: 'Operator Log',
      subtitle:
          '${_filters.periodLabel} · ${_filters.sourceScopeLabel}${_filters.userScopeSuffix}$deviceSuffix',
      stats: <ReportStat>[
        ReportStat('Operators', '${summaries.length}'),
        ReportStat('Item Lines', '${rows.length}'),
        ReportStat('Net Units', '$units'),
        ReportStat('Net Amount', 'PKR ${amount.toStringAsFixed(0)}'),
      ],
      sections: <ReportTableSection>[
        ReportTableSection(
          title: 'Per Operator',
          headers: const <String>[
            'Operator',
            'Machine',
            'Orders',
            'Units',
            'Amount (PKR)',
            'First Entry',
            'Last Entry',
          ],
          rows: summaries
              .map(
                (_OperatorSummary s) => <String>[
                  s.name,
                  s.devices.join(', '),
                  '${s.orders}',
                  '${s.units}',
                  s.amount.toStringAsFixed(0),
                  formatDateTimeCompact(s.first),
                  formatDateTimeCompact(s.last),
                ],
              )
              .toList(),
        ),
        ReportTableSection(
          title: 'Item Log',
          headers: const <String>[
            'Time',
            'Operator',
            'Machine',
            'Order',
            'Source',
            'Item',
            'Qty',
            'Amount (PKR)',
          ],
          rows: rows
              .map(
                (_LogRow r) => <String>[
                  formatDateTimeCompact(r.order.createdAt),
                  _operatorOf(r.order),
                  _deviceOf(r.order),
                  r.order.orderId,
                  r.order.source.label,
                  r.line.itemName,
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

class _LogRow {
  const _LogRow({required this.order, required this.line});

  final OrderRecord order;
  final OrderLine line;
}

class _OperatorSummary {
  _OperatorSummary({
    required this.userId,
    required this.name,
    required this.first,
    required this.last,
  });

  final String userId;
  final String name;
  final Set<String> devices = <String>{};
  int orders = 0;
  int units = 0;
  double amount = 0;
  DateTime first;
  DateTime last;
}
