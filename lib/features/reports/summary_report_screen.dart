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
  _SummarySortMode _sortMode = _SummarySortMode.menu;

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
        final _Aggregate agg = byItem.putIfAbsent(
          l.itemId,
          () => _Aggregate(
            id: l.itemId,
            name: l.itemName,
            categoryId: l.categoryId,
            unitPrice: l.unitPrice,
          ),
        );
        agg.count += l.quantity;
        agg.total += l.lineTotal;
      }
    }
    return _sortAggregates(byItem.values.toList());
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
        final _Aggregate agg = byCat.putIfAbsent(
          l.categoryId,
          () => _Aggregate(
            id: l.categoryId,
            name: catName,
            categoryId: l.categoryId,
          ),
        );
        agg.count += l.quantity;
        agg.total += l.lineTotal;
      }
    }
    return _sortAggregates(byCat.values.toList(), categoriesOnly: true);
  }

  List<_Aggregate> _sortAggregates(
    List<_Aggregate> rows, {
    bool categoriesOnly = false,
  }) {
    switch (_sortMode) {
      case _SummarySortMode.alphabetical:
        rows.sort(
          (_Aggregate a, _Aggregate b) =>
              a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      case _SummarySortMode.menu:
        if (categoriesOnly) {
          rows.sort((_Aggregate a, _Aggregate b) {
            final int ia = widget.controller.categories
                .indexWhere((c) => c.id == a.id);
            final int ib = widget.controller.categories
                .indexWhere((c) => c.id == b.id);
            if (ia >= 0 && ib >= 0) return ia.compareTo(ib);
            return a.name.compareTo(b.name);
          });
        } else {
          rows.sort((_Aggregate a, _Aggregate b) {
            final int ia =
                widget.controller.items.indexWhere((i) => i.id == a.id);
            final int ib =
                widget.controller.items.indexWhere((i) => i.id == b.id);
            if (ia >= 0 && ib >= 0 && ia != ib) return ia.compareTo(ib);
            final int ca = widget.controller.categories
                .indexWhere((c) => c.id == a.categoryId);
            final int cb = widget.controller.categories
                .indexWhere((c) => c.id == b.categoryId);
            if (ca != cb) return ca.compareTo(cb);
            return a.name.compareTo(b.name);
          });
        }
      case _SummarySortMode.category:
        rows.sort((_Aggregate a, _Aggregate b) {
          final int ca = widget.controller.categories
              .indexWhere((c) => c.id == a.categoryId);
          final int cb = widget.controller.categories
              .indexWhere((c) => c.id == b.categoryId);
          if (ca != cb) return ca.compareTo(cb);
          return a.name.compareTo(b.name);
        });
      case _SummarySortMode.revenue:
        rows.sort((_Aggregate a, _Aggregate b) => b.total.compareTo(a.total));
    }
    return rows;
  }

  List<_Aggregate> _aggregatePayments(List<OrderRecord> orders) {
    final Map<String, _Aggregate> byPay = <String, _Aggregate>{};
    for (final OrderRecord o in orders) {
      final _Aggregate agg = byPay.putIfAbsent(
        o.paymentMethod.label,
        () => _Aggregate(id: o.paymentMethod.label, name: o.paymentMethod.label),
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
        ReportCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: <Widget>[
              Text(
                'Item order:',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppUi.ink(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _SummarySortMode.values.map((_SummarySortMode mode) {
                    final bool selected = mode == _sortMode;
                    return ChoiceChip(
                      label: Text(mode.label),
                      selected: selected,
                      onSelected: (_) => setState(() => _sortMode = mode),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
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
        _summaryTable(context, 'By Item', itemList, grandTotal),
        _summaryTable(context, 'By Category', catList, grandTotal),
        _summaryTable(context, 'By Payment Method', payList, grandTotal),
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
        headers: const <String>['Sr', 'Title', 'Qty', 'Total (PKR)', 'Share %'],
        rows: <List<String>>[
          for (int i = 0; i < rows.length; i++)
            <String>[
              '${i + 1}',
              rows[i].name,
              '${rows[i].count}',
              rows[i].total.toStringAsFixed(0),
              grandTotal == 0
                  ? '0'
                  : (rows[i].total / grandTotal * 100).toStringAsFixed(1),
            ],
        ],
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

  Widget _summaryTable(
    BuildContext context,
    String title,
    List<_Aggregate> rows,
    double grandTotal,
  ) {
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
                ReportTh('Sr', flex: 1),
                ReportTh('Title', flex: 4),
                ReportTh('Qty', flex: 1),
                ReportTh('Total', end: true, flex: 2),
                ReportTh('Share', end: true, flex: 1),
              ],
            ),
            Divider(height: 16, color: AppUi.border(context)),
            ...rows.asMap().entries.map((MapEntry<int, _Aggregate> entry) {
              final int sr = entry.key + 1;
              final _Aggregate a = entry.value;
              final double share =
                  grandTotal == 0 ? 0 : a.total / grandTotal * 100;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          flex: 1,
                          child: Text(
                            '$sr',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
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

enum _SummarySortMode {
  menu,
  alphabetical,
  category,
  revenue,
}

extension on _SummarySortMode {
  String get label => switch (this) {
        _SummarySortMode.menu => 'Menu',
        _SummarySortMode.alphabetical => 'A–Z',
        _SummarySortMode.category => 'Category',
        _SummarySortMode.revenue => 'Revenue',
      };
}

class _Aggregate {
  _Aggregate({
    required this.id,
    required this.name,
    this.categoryId = '',
    this.unitPrice = 0,
  });

  final String id;
  final String name;
  final String categoryId;
  final double unitPrice;
  int count = 0;
  double total = 0;
}
