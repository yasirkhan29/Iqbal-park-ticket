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
      if (!_filters.matchesSource(o.source)) return false;
      return true;
    }).toList();
  }

  /// Date / branch / user filters only — always includes every payment method
  /// so the Cash receipt block stays complete even if payment filter is set.
  List<OrderRecord> get _ordersInWindow {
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
      return true;
    }).toList();
  }

  List<OrderRecord> get _ordersForCashSummary => _ordersInWindow
      .where((OrderRecord o) => o.paymentMethod == PaymentMethod.cash)
      .toList();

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
      agg.count += o.netUnitCount;
      agg.total += o.total;
    }
    return byPay.values.toList()
      ..sort((_Aggregate a, _Aggregate b) => b.total.compareTo(a.total));
  }

  @override
  Widget build(BuildContext context) {
    final bool showFilters = context.watch<ReportShellBridge>().showFilters;
    final List<OrderRecord> orders = _orders;
    final List<_Aggregate> itemList = _aggregateItems(orders);
    final List<_Aggregate> catList = _aggregateCategories(orders);
    final List<_Aggregate> payList = _aggregatePayments(orders);
    final double grandTotal =
        orders.fold<double>(0, (double a, OrderRecord o) => a + o.total);
    final int grandTickets =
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
    final double discountTotal = orders.fold<double>(
      0,
      (double a, OrderRecord o) => a + o.discount,
    );
    final int discountedOrders =
        orders.where((OrderRecord o) => o.discount > 0).length;

    return ReportPageBody(
      children: <Widget>[
        ReportPageHeader(
          title: _filters.source == null
              ? 'Summary Report'
              : 'Summary Report — ${_filters.sourceScopeLabel}',
          subtitle:
              'Online vs Offline sales, discount, Cash receipt summary, plus totals by item, category and payment. '
              'Filter Ticket or Food; print uses the same totals.',
          icon: Icons.pie_chart_outline,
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
              label: 'Discount',
              value: 'PKR ${discountTotal.toStringAsFixed(0)}',
              icon: Icons.local_offer_outlined,
              accent: const Color(0xFFE85D5D),
            ),
            ReportStatItem(
              label: 'Online Sales',
              value: 'PKR ${onlineTotal.toStringAsFixed(0)}',
              icon: Icons.cloud_done_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
            if (offlineOrders.isNotEmpty)
              ReportStatItem(
                label: 'Offline Sales',
                value: 'PKR ${offlineTotal.toStringAsFixed(0)}',
                icon: Icons.cloud_off_outlined,
                accent: const Color(0xFFFFB155),
              ),
            ReportStatItem(
              label: 'Orders',
              value: '${orders.length}',
              icon: Icons.receipt_long_outlined,
              accent: const Color(0xFFAF7CFF),
            ),
          ],
        ),
        ReportActionBar(
          buildDocument: _buildDocument,
          controller: widget.controller,
          defaultType: _filters.source?.label ?? 'Summary',
          totalAmount: grandTotal,
          totalTickets: grandTickets,
          supportsFilters: true,
        ),
        _discountSummary(
          context,
          discountTotal: discountTotal,
          discountedOrders: discountedOrders,
          orderCount: orders.length,
          grandTotal: grandTotal,
        ),
        if (offlineOrders.isNotEmpty)
          _connectivitySummary(
            context,
            onlineOrders: onlineOrders,
            offlineOrders: offlineOrders,
            onlineTotal: onlineTotal,
            offlineTotal: offlineTotal,
            grandTotal: grandTotal,
          ),
        _cashReceiptSummary(
          context,
          _ordersForCashSummary,
          _ordersInWindow.fold<double>(
            0,
            (double a, OrderRecord o) => a + o.total,
          ),
        ),
        _summaryTable(context, 'By Item', itemList, grandTotal),
        _summaryTable(context, 'By Category', catList, grandTotal),
        _summaryTable(context, 'By Payment Method', payList, grandTotal),
      ],
    );
  }

  /// Discount totals for the filtered period.
  Widget _discountSummary(
    BuildContext context, {
    required double discountTotal,
    required int discountedOrders,
    required int orderCount,
    required double grandTotal,
  }) {
    final double gross = grandTotal + discountTotal;
    final double share = gross == 0 ? 0 : discountTotal / gross * 100;

    return ReportCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const ReportSectionTitle(
            title: 'Discount Summary',
            subtitle:
                'Total discount given on Ticket Booking / Food POS orders',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              _cashStatChip(
                context,
                'Total Discount',
                'PKR ${discountTotal.toStringAsFixed(0)}',
                Icons.local_offer_outlined,
                const Color(0xFFE85D5D),
              ),
              _cashStatChip(
                context,
                'Discounted Orders',
                '$discountedOrders / $orderCount',
                Icons.receipt_long_outlined,
                const Color(0xFFFFB155),
              ),
              _cashStatChip(
                context,
                'Gross before Discount',
                'PKR ${gross.toStringAsFixed(0)}',
                Icons.account_balance_wallet_outlined,
                const Color(0xFFAF7CFF),
              ),
              _cashStatChip(
                context,
                'Discount Share',
                '${share.toStringAsFixed(1)}%',
                Icons.pie_chart_outline,
                const Color(0xFF5CD6FF),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Online vs Offline sales split for the filtered period.
  Widget _connectivitySummary(
    BuildContext context, {
    required List<OrderRecord> onlineOrders,
    required List<OrderRecord> offlineOrders,
    required double onlineTotal,
    required double offlineTotal,
    required double grandTotal,
  }) {
    final double onlineShare =
        grandTotal == 0 ? 0 : onlineTotal / grandTotal * 100;
    final double offlineShare =
        grandTotal == 0 ? 0 : offlineTotal / grandTotal * 100;
    final int onlineTickets = onlineOrders.fold<int>(
      0,
      (int a, OrderRecord o) => a + o.netUnitCount,
    );
    final int offlineTickets = offlineOrders.fold<int>(
      0,
      (int a, OrderRecord o) => a + o.netUnitCount,
    );

    return ReportCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const ReportSectionTitle(
            title: 'Online vs Offline Sales',
            subtitle:
                'Online = saved to server · Offline = Hive / queued when LAN was down',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              _cashStatChip(
                context,
                'Online Total',
                'PKR ${onlineTotal.toStringAsFixed(0)}',
                Icons.cloud_done_outlined,
                const Color(0xFF5CD6FF),
              ),
              _cashStatChip(
                context,
                'Online Orders',
                '${onlineOrders.length} · $onlineTickets tix',
                Icons.receipt_long_outlined,
                const Color(0xFF5CD6FF),
              ),
              _cashStatChip(
                context,
                'Online Share',
                '${onlineShare.toStringAsFixed(1)}%',
                Icons.pie_chart_outline,
                const Color(0xFF5CD6FF),
              ),
              _cashStatChip(
                context,
                'Offline Total',
                'PKR ${offlineTotal.toStringAsFixed(0)}',
                Icons.cloud_off_outlined,
                const Color(0xFFFFB155),
              ),
              _cashStatChip(
                context,
                'Offline Orders',
                '${offlineOrders.length} · $offlineTickets tix',
                Icons.receipt_long_outlined,
                const Color(0xFFFFB155),
              ),
              _cashStatChip(
                context,
                'Offline Share',
                '${offlineShare.toStringAsFixed(1)}%',
                Icons.pie_chart_outline,
                const Color(0xFFFFB155),
              ),
              _cashStatChip(
                context,
                'Difference',
                'PKR ${(onlineTotal - offlineTotal).toStringAsFixed(0)}',
                Icons.compare_arrows_outlined,
                const Color(0xFF2ED47A),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Full Cash receipt-style breakdown (always Cash-only, independent of
  /// payment-method filter).
  Widget _cashReceiptSummary(
    BuildContext context,
    List<OrderRecord> cashOrders,
    double filteredGrandTotal,
  ) {
    final String cashLabel = PaymentMethod.cash.label;
    final double cashTotal =
        cashOrders.fold<double>(0, (double a, OrderRecord o) => a + o.total);
    final int cashTickets =
        cashOrders.fold<int>(0, (int a, OrderRecord o) => a + o.netUnitCount);
    final List<_Aggregate> cashItems = _aggregateItems(cashOrders);
    final double cashShare =
        filteredGrandTotal == 0 ? 0 : cashTotal / filteredGrandTotal * 100;

    return ReportCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ReportSectionTitle(
            title: 'Cash Receipt Summary',
            subtitle: cashOrders.isEmpty
                ? 'No Cash payments in selected filters'
                : '${cashOrders.length} Cash receipts · ${cashShare.toStringAsFixed(1)}% of filtered sales',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              _cashStatChip(
                context,
                'Cash Total',
                'PKR ${cashTotal.toStringAsFixed(0)}',
                Icons.payments_outlined,
                const Color(0xFF2ED47A),
              ),
              _cashStatChip(
                context,
                'Cash Tickets',
                '$cashTickets',
                Icons.confirmation_number_outlined,
                const Color(0xFFFFB155),
              ),
              _cashStatChip(
                context,
                'Cash Orders',
                '${cashOrders.length}',
                Icons.receipt_long_outlined,
                const Color(0xFF5CD6FF),
              ),
              _cashStatChip(
                context,
                'Method',
                cashLabel,
                Icons.account_balance_wallet_outlined,
                const Color(0xFFAF7CFF),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (cashOrders.isEmpty)
            const ReportEmptyState(
              message: 'No Cash receipts for the selected filters.',
              icon: Icons.payments_outlined,
            )
          else ...<Widget>[
            Text(
              'Items sold on Cash',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AppUi.ink(context),
              ),
            ),
            const SizedBox(height: 10),
            const Row(
              children: <Widget>[
                ReportTh('Sr', flex: 1),
                ReportTh('Item', flex: 3),
                ReportTh('Type', flex: 1),
                ReportTh('Price', end: true, flex: 1),
                ReportTh('Qty', flex: 1),
                ReportTh('Total', end: true, flex: 2),
              ],
            ),
            Divider(height: 16, color: AppUi.border(context)),
            ...cashItems.asMap().entries.map((MapEntry<int, _Aggregate> e) {
              final _Aggregate a = e.value;
              final bool isReturn = a.count < 0 || a.total < 0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: <Widget>[
                    ReportTd(
                      flex: 1,
                      Text(
                        '${e.key + 1}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    ReportTd(
                      flex: 3,
                      Text(
                        a.name,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isReturn ? const Color(0xFFE85D5D) : null,
                        ),
                      ),
                    ),
                    ReportTd(flex: 1, _typeLabel(isReturn)),
                    ReportTd(
                      flex: 1,
                      end: true,
                      Text(
                        a.unitPrice > 0
                            ? a.unitPrice.toStringAsFixed(0)
                            : '-',
                        textAlign: TextAlign.right,
                      ),
                    ),
                    ReportTd(
                      flex: 1,
                      Text(
                        '${a.count}',
                        style: TextStyle(
                          fontWeight: isReturn ? FontWeight.w800 : null,
                          color: isReturn ? const Color(0xFFE85D5D) : null,
                        ),
                      ),
                    ),
                    ReportTd(
                      flex: 2,
                      end: true,
                      Text(
                        'PKR ${a.total.toStringAsFixed(0)}',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: isReturn ? const Color(0xFFE85D5D) : null,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 12),
            Text(
              'Cash receipts',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AppUi.ink(context),
              ),
            ),
            const SizedBox(height: 10),
            const Row(
              children: <Widget>[
                ReportTh('Receipt', flex: 2),
                ReportTh('Type', flex: 1),
                ReportTh('Date', flex: 2),
                ReportTh('Tickets', flex: 1),
                ReportTh('Amount', end: true, flex: 2),
              ],
            ),
            Divider(height: 16, color: AppUi.border(context)),
            ...cashOrders.take(50).map((OrderRecord o) {
              final bool isReturn =
                  o.isReturnOrder || o.total < 0 || o.hasReturnLines;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: <Widget>[
                    ReportTd(
                      flex: 2,
                      Text(
                        o.orderId,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isReturn ? const Color(0xFFE85D5D) : null,
                        ),
                      ),
                    ),
                    ReportTd(flex: 1, _typeLabel(isReturn)),
                    ReportTd(
                      flex: 2,
                      Text(
                        formatDateTimeCompact(o.createdAt),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ReportTd(
                      flex: 1,
                      Text(
                        '${o.netUnitCount}',
                        style: TextStyle(
                          fontWeight: isReturn ? FontWeight.w800 : null,
                          color: isReturn ? const Color(0xFFE85D5D) : null,
                        ),
                      ),
                    ),
                    ReportTd(
                      flex: 2,
                      end: true,
                      Text(
                        'PKR ${o.total.toStringAsFixed(0)}',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: isReturn ? const Color(0xFFE85D5D) : null,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
            if (cashOrders.length > 50)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Showing first 50 of ${cashOrders.length} Cash receipts.',
                  style: TextStyle(color: AppUi.muted(context), fontSize: 12),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _cashStatChip(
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
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppUi.ink(context),
            ),
          ),
        ],
      ),
    );
  }

  ReportDocument _buildDocument() {
    final List<OrderRecord> orders = _orders;
    final double grandTotal =
        orders.fold<double>(0, (double a, OrderRecord o) => a + o.total);
    final int grandTickets =
        orders.fold<int>(0, (int a, OrderRecord o) => a + o.netUnitCount);

    ReportTableSection section(String title, List<_Aggregate> rows) {
      return ReportTableSection(
        title: title,
        headers: const <String>[
          'Sr',
          'Title',
          'Type',
          'Price',
          'Qty',
          'Total (PKR)',
          'Share %',
        ],
        rows: <List<String>>[
          for (int i = 0; i < rows.length; i++)
            <String>[
              '${i + 1}',
              rows[i].name,
              (rows[i].count < 0 || rows[i].total < 0) ? 'Return' : 'Sale',
              rows[i].unitPrice > 0
                  ? rows[i].unitPrice.toStringAsFixed(0)
                  : '-',
              '${rows[i].count}',
              rows[i].total.toStringAsFixed(0),
              grandTotal == 0
                  ? '0'
                  : (rows[i].total / grandTotal * 100).toStringAsFixed(1),
            ],
        ],
      );
    }

    final List<OrderRecord> cashOrders = _ordersForCashSummary;
    final double cashTotal =
        cashOrders.fold<double>(0, (double a, OrderRecord o) => a + o.total);
    final List<_Aggregate> cashItems = _aggregateItems(cashOrders);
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
    final double discountTotal = orders.fold<double>(
      0,
      (double a, OrderRecord o) => a + o.discount,
    );
    final int discountedOrders =
        orders.where((OrderRecord o) => o.discount > 0).length;

    return ReportDocument(
      title: _filters.source == null
          ? 'Summary Report'
          : 'Summary Report — ${_filters.sourceScopeLabel}',
      subtitle: '${_filters.periodLabel} · ${_filters.sourceScopeLabel}${_filters.userScopeSuffix}',
      stats: <ReportStat>[
        ReportStat('Total Sales', 'PKR ${grandTotal.toStringAsFixed(0)}'),
        ReportStat('Discount', 'PKR ${discountTotal.toStringAsFixed(0)}'),
        ReportStat(
          'Gross before Discount',
          'PKR ${(grandTotal + discountTotal).toStringAsFixed(0)}',
        ),
        ReportStat('Discounted Orders', '$discountedOrders'),
        ReportStat('Online Sales', 'PKR ${onlineTotal.toStringAsFixed(0)}'),
        if (offlineOrders.isNotEmpty) ...<ReportStat>[
          ReportStat('Offline Sales', 'PKR ${offlineTotal.toStringAsFixed(0)}'),
          ReportStat(
            'Online - Offline',
            'PKR ${(onlineTotal - offlineTotal).toStringAsFixed(0)}',
          ),
        ],
        ReportStat('Tickets Sold', '$grandTickets'),
        ReportStat('Orders', '${orders.length}'),
        ReportStat('Cash Total', 'PKR ${cashTotal.toStringAsFixed(0)}'),
        ReportStat('Cash Orders', '${cashOrders.length}'),
      ],
      sections: <ReportTableSection>[
        ReportTableSection(
          title: 'Discount Summary',
          headers: const <String>['Metric', 'Value'],
          rows: <List<String>>[
            <String>['Total Discount (PKR)', discountTotal.toStringAsFixed(0)],
            <String>['Discounted Orders', '$discountedOrders'],
            <String>[
              'Gross before Discount (PKR)',
              (grandTotal + discountTotal).toStringAsFixed(0),
            ],
            <String>[
              'Net Sales after Discount (PKR)',
              grandTotal.toStringAsFixed(0),
            ],
          ],
        ),
        if (offlineOrders.isNotEmpty)
          ReportTableSection(
            title: 'Online vs Offline Sales',
            headers: const <String>[
              'Mode',
              'Orders',
              'Tickets',
              'Total (PKR)',
              'Share %',
            ],
            rows: <List<String>>[
              <String>[
                'Online',
                '${onlineOrders.length}',
                '${onlineOrders.fold<int>(0, (int a, OrderRecord o) => a + o.netUnitCount)}',
                onlineTotal.toStringAsFixed(0),
                grandTotal == 0
                    ? '0'
                    : (onlineTotal / grandTotal * 100).toStringAsFixed(1),
              ],
              <String>[
                'Offline',
                '${offlineOrders.length}',
                '${offlineOrders.fold<int>(0, (int a, OrderRecord o) => a + o.netUnitCount)}',
                offlineTotal.toStringAsFixed(0),
                grandTotal == 0
                    ? '0'
                    : (offlineTotal / grandTotal * 100).toStringAsFixed(1),
              ],
            ],
          ),
        ReportTableSection(
          title: 'Cash Receipt Summary — Items',
          headers: const <String>[
            'Sr',
            'Item',
            'Type',
            'Price',
            'Qty',
            'Total (PKR)',
          ],
          rows: <List<String>>[
            for (int i = 0; i < cashItems.length; i++)
              <String>[
                '${i + 1}',
                cashItems[i].name,
                (cashItems[i].count < 0 || cashItems[i].total < 0)
                    ? 'Return'
                    : 'Sale',
                cashItems[i].unitPrice > 0
                    ? cashItems[i].unitPrice.toStringAsFixed(0)
                    : '-',
                '${cashItems[i].count}',
                cashItems[i].total.toStringAsFixed(0),
              ],
          ],
        ),
        ReportTableSection(
          title: 'Cash Receipts',
          headers: const <String>[
            'Receipt',
            'Type',
            'Mode',
            'Date',
            'Tickets',
            'Amount (PKR)',
          ],
          rows: <List<String>>[
            for (final OrderRecord o in cashOrders.take(100))
              <String>[
                o.orderId,
                (o.isReturnOrder || o.total < 0 || o.hasReturnLines)
                    ? 'Return'
                    : 'Sale',
                o.connectivityLabel,
                formatDateTimeCompact(o.createdAt),
                '${o.netUnitCount}',
                o.total.toStringAsFixed(0),
              ],
          ],
        ),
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
    final double maxVal = rows.fold<double>(
      0,
      (double a, _Aggregate r) => r.total.abs() > a ? r.total.abs() : a,
    );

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
                ReportTh('Title', flex: 3),
                ReportTh('Type', flex: 1),
                ReportTh('Price', end: true, flex: 1),
                ReportTh('Qty', flex: 1),
                ReportTh('Total', end: true, flex: 2),
                ReportTh('Share', end: true, flex: 1),
              ],
            ),
            Divider(height: 16, color: AppUi.border(context)),
            ...rows.asMap().entries.map((MapEntry<int, _Aggregate> entry) {
              final int sr = entry.key + 1;
              final _Aggregate a = entry.value;
              final bool isReturn = a.count < 0 || a.total < 0;
              final double share =
                  grandTotal == 0 ? 0 : a.total / grandTotal * 100;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        ReportTd(
                          flex: 1,
                          Text(
                            '$sr',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        ReportTd(
                          flex: 3,
                          Text(
                            a.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: isReturn ? const Color(0xFFE85D5D) : null,
                            ),
                          ),
                        ),
                        ReportTd(flex: 1, _typeLabel(isReturn)),
                        ReportTd(
                          flex: 1,
                          end: true,
                          Text(
                            a.unitPrice > 0
                                ? a.unitPrice.toStringAsFixed(0)
                                : '-',
                            textAlign: TextAlign.right,
                          ),
                        ),
                        ReportTd(
                          flex: 1,
                          Text(
                            '${a.count}',
                            style: TextStyle(
                              fontWeight: isReturn ? FontWeight.w800 : null,
                              color:
                                  isReturn ? const Color(0xFFE85D5D) : null,
                            ),
                          ),
                        ),
                        ReportTd(
                          flex: 2,
                          end: true,
                          Text(
                            'PKR ${a.total.toStringAsFixed(0)}',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color:
                                  isReturn ? const Color(0xFFE85D5D) : null,
                            ),
                          ),
                        ),
                        ReportTd(
                          flex: 1,
                          end: true,
                          Text(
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
                        value: maxVal == 0 ? 0 : a.total.abs() / maxVal,
                        minHeight: 6,
                        backgroundColor: alpha(
                          isReturn
                              ? const Color(0xFFE85D5D)
                              : const Color(0xFF2ED47A),
                          0.12,
                        ),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isReturn
                              ? const Color(0xFFE85D5D)
                              : const Color(0xFF2ED47A),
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

  Widget _typeLabel(bool isReturn) {
    return Text(
      isReturn ? 'Return' : 'Sale',
      style: TextStyle(
        fontWeight: FontWeight.w800,
        fontSize: 12,
        color: isReturn ? const Color(0xFFE85D5D) : const Color(0xFF2ED47A),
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
