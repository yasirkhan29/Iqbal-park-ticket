import 'package:flutter/material.dart';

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

/// Summary Report – aggregated numbers by item, category and payment method.
class SummaryReportScreen extends StatefulWidget {
  const SummaryReportScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SummaryReportScreen> createState() => _SummaryReportScreenState();
}

class _SummaryReportScreenState extends State<SummaryReportScreen> {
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
      return true;
    }).toList();
  }

  List<_Aggregate> _aggregateItems(List<OrderRecord> orders) {
    final Map<String, _Aggregate> byItem = <String, _Aggregate>{};
    for (final OrderRecord o in orders) {
      for (final OrderLine l in o.lines) {
        if (_filters.categoryId != null &&
            l.categoryId != _filters.categoryId) {
          continue;
        }
        if (_filters.itemId != null && l.itemId != _filters.itemId) continue;
        final _Aggregate agg =
            byItem.putIfAbsent(l.itemId, () => _Aggregate(name: l.itemName));
        agg.count += l.quantity;
        agg.total += l.lineTotal;
      }
    }
    return byItem.values.toList()
      ..sort((_Aggregate a, _Aggregate b) => b.total.compareTo(a.total));
  }

  List<_Aggregate> _aggregateCategories(List<OrderRecord> orders) {
    final Map<String, _Aggregate> byCat = <String, _Aggregate>{};
    for (final OrderRecord o in orders) {
      for (final OrderLine l in o.lines) {
        if (_filters.categoryId != null &&
            l.categoryId != _filters.categoryId) {
          continue;
        }
        if (_filters.itemId != null && l.itemId != _filters.itemId) continue;
        final String catName = widget.controller.categories
            .firstWhere(
              (c) => c.id == l.categoryId,
              orElse: () => widget.controller.categories.first,
            )
            .name;
        final _Aggregate agg =
            byCat.putIfAbsent(l.categoryId, () => _Aggregate(name: catName));
        agg.count += l.quantity;
        agg.total += l.lineTotal;
      }
    }
    return byCat.values.toList()
      ..sort((_Aggregate a, _Aggregate b) => b.total.compareTo(a.total));
  }

  List<_Aggregate> _aggregatePayments(List<OrderRecord> orders) {
    final Map<String, _Aggregate> byPay = <String, _Aggregate>{};
    for (final OrderRecord o in orders) {
      final _Aggregate agg = byPay.putIfAbsent(
        o.paymentMethod.label,
        () => _Aggregate(name: o.paymentMethod.label),
      );
      agg.count += o.ticketCount;
      agg.total += o.total;
    }
    return byPay.values.toList()
      ..sort((_Aggregate a, _Aggregate b) => b.total.compareTo(a.total));
  }

  @override
  Widget build(BuildContext context) {
    final List<OrderRecord> orders = _orders;
    final List<_Aggregate> itemList = _aggregateItems(orders);
    final List<_Aggregate> catList = _aggregateCategories(orders);
    final List<_Aggregate> payList = _aggregatePayments(orders);
    final double grandTotal =
        orders.fold<double>(0, (double a, OrderRecord o) => a + o.total);
    final int grandTickets =
        orders.fold<int>(0, (int a, OrderRecord o) => a + o.ticketCount);

    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Summary Report',
          subtitle: 'Aggregated sales by item, category and payment method.',
          icon: Icons.pie_chart_outline,
        ),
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
              label: 'Total Sales',
              value: 'PKR ${grandTotal.toStringAsFixed(0)}',
              icon: Icons.payments_outlined,
              accent: const Color(0xFF2ED47A),
            ),
            ReportStatItem(
              label: 'Tickets Sold',
              value: '$grandTickets',
              icon: Icons.confirmation_number_outlined,
              accent: const Color(0xFFFFB155),
            ),
            ReportStatItem(
              label: 'Orders',
              value: '${orders.length}',
              icon: Icons.receipt_long_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
          ],
        ),
        ReportActionBar(
          buildDocument: _buildDocument,
          controller: widget.controller,
          defaultType: 'Summary',
          totalAmount: grandTotal,
          totalTickets: grandTickets,
        ),
        _summaryTable('By Item', itemList, grandTotal),
        _summaryTable('By Category', catList, grandTotal),
        _summaryTable('By Payment Method', payList, grandTotal),
      ],
    );
  }

  ReportDocument _buildDocument() {
    final List<OrderRecord> orders = _orders;
    final double grandTotal =
        orders.fold<double>(0, (double a, OrderRecord o) => a + o.total);
    final int grandTickets =
        orders.fold<int>(0, (int a, OrderRecord o) => a + o.ticketCount);

    ReportTableSection section(String title, List<_Aggregate> rows) {
      return ReportTableSection(
        title: title,
        headers: const <String>['Name', 'Qty', 'Total (PKR)', 'Share %'],
        rows: rows
            .map(
              (_Aggregate a) => <String>[
                a.name,
                '${a.count}',
                a.total.toStringAsFixed(0),
                grandTotal == 0
                    ? '0'
                    : (a.total / grandTotal * 100).toStringAsFixed(1),
              ],
            )
            .toList(),
      );
    }

    return ReportDocument(
      title: 'Summary Report',
      subtitle:
          '${formatShortDate(_filters.from)} – ${formatShortDate(_filters.to)}',
      stats: <ReportStat>[
        ReportStat('Total Sales', 'PKR ${grandTotal.toStringAsFixed(0)}'),
        ReportStat('Tickets Sold', '$grandTickets'),
        ReportStat('Orders', '${orders.length}'),
      ],
      sections: <ReportTableSection>[
        section('By Item', _aggregateItems(orders)),
        section('By Category', _aggregateCategories(orders)),
        section('By Payment Method', _aggregatePayments(orders)),
      ],
    );
  }

  Widget _summaryTable(String title, List<_Aggregate> rows, double grandTotal) {
    final double maxVal =
        rows.fold<double>(0, (double a, _Aggregate r) => r.total > a ? r.total : a);

    return ReportCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ReportSectionTitle(
            title: title,
            subtitle: rows.isEmpty
                ? 'No data for selected filters'
                : '${rows.length} groups',
          ),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            const ReportEmptyState(message: 'No data for the selected filters.')
          else ...<Widget>[
            const Row(
              children: <Widget>[
                ReportTh('Name', flex: 4),
                ReportTh('Qty', flex: 1),
                ReportTh('Total', end: true, flex: 2),
                ReportTh('Share', end: true, flex: 1),
              ],
            ),
            Divider(height: 16, color: alpha(Colors.white, 0.16)),
            ...rows.map((_Aggregate a) {
              final double share =
                  grandTotal == 0 ? 0 : a.total / grandTotal * 100;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          flex: 4,
                          child: Text(
                            a.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Expanded(flex: 1, child: Text('${a.count}')),
                        Expanded(
                          flex: 2,
                          child: Text(
                            'PKR ${a.total.toStringAsFixed(0)}',
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Expanded(
                          flex: 1,
                          child: Text(
                            '${share.toStringAsFixed(1)}%',
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: maxVal == 0 ? 0 : a.total / maxVal,
                        minHeight: 6,
                        backgroundColor: alpha(const Color(0xFF2ED47A), 0.12),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFF2ED47A),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _Aggregate {
  _Aggregate({required this.name});
  final String name;
  int count = 0;
  double total = 0;
}
