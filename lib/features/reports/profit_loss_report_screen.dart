import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/report_export_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/app_enums.dart';
import '../../models/booking_record.dart';
import '../../models/closing_session.dart';
import '../../models/denomination.dart';
import '../../models/order_line.dart';
import '../../models/order_record.dart';
import '../../providers/app_controller.dart';
import 'report_action_bar.dart';
import 'report_filters.dart';
import 'report_layout.dart';
import 'report_shell_bridge.dart';

/// Profit & Loss — Income, Return Tickets, Expenses (no double counting).
class ProfitLossReportScreen extends StatefulWidget {
  const ProfitLossReportScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<ProfitLossReportScreen> createState() => _ProfitLossReportScreenState();
}

class _ProfitLossReportScreenState extends State<ProfitLossReportScreen> {
  late ReportFilterState _filters;

  @override
  void initState() {
    super.initState();
    _filters = ReportFilterState.today();
  }

  DateTime get _from => DateTime(
        _filters.from.year,
        _filters.from.month,
        _filters.from.day,
      );

  DateTime get _to => DateTime(
        _filters.to.year,
        _filters.to.month,
        _filters.to.day,
        23,
        59,
        59,
      );

  List<OrderRecord> get _orders {
    return widget.controller.allOrders.where((OrderRecord o) {
      if (o.createdAt.isBefore(_from) || o.createdAt.isAfter(_to)) return false;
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

  List<BookingRecord> get _bookings {
    return widget.controller.bookings.where((BookingRecord b) {
      if (b.createdAt.isBefore(_from) || b.createdAt.isAfter(_to)) return false;
      if (_filters.paymentLabel != null &&
          b.paymentMethod.label != _filters.paymentLabel) {
        return false;
      }
      return true;
    }).toList();
  }

  List<ClosingSession> get _closings {
    return widget.controller.allClosings.where((ClosingSession s) {
      if (s.closedAt.isBefore(_from) || s.closedAt.isAfter(_to)) return false;
      if (_filters.branchId != null && s.branchId != _filters.branchId) {
        return false;
      }
      if (_filters.userId != null && s.userId != _filters.userId) return false;
      return true;
    }).toList();
  }

  _ProfitLossData _buildData() {
    double ticketIncome = 0;
    double foodIncome = 0;
    double otherIncome = 0;
    double bookingIncome = 0;
    double onlineIncome = 0;
    double offlineIncome = 0;

    double ticketReturns = 0;
    double foodReturns = 0;
    double otherReturns = 0;
    int returnUnits = 0;
    final List<_PlLine> returnLines = <_PlLine>[];

    for (final OrderRecord o in _orders) {
      for (final OrderLine line in o.lines) {
        if (line.quantity > 0) {
          final double amount = line.lineTotal;
          if (o.source == OrderSource.ticketBooking) {
            ticketIncome += amount;
          } else if (o.source == OrderSource.foodPos) {
            foodIncome += amount;
          } else {
            otherIncome += amount;
          }
          if (o.isOfflineSale) {
            offlineIncome += amount;
          } else {
            onlineIncome += amount;
          }
        } else if (line.quantity < 0) {
          final double amount = line.lineTotal.abs();
          returnUnits += line.quantity.abs();
          if (o.source == OrderSource.ticketBooking) {
            ticketReturns += amount;
          } else if (o.source == OrderSource.foodPos) {
            foodReturns += amount;
          } else {
            otherReturns += amount;
          }
          returnLines.add(
            _PlLine(
              label:
                  '${line.itemName} · ${o.orderId} · ${formatDateTimeCompact(o.createdAt)}',
              amount: amount,
            ),
          );
        }
      }
    }

    for (final BookingRecord b in _bookings) {
      if (b.finalAmount > 0) {
        bookingIncome += b.finalAmount;
        onlineIncome += b.finalAmount;
      } else if (b.finalAmount < 0) {
        otherReturns += b.finalAmount.abs();
        returnLines.add(
          _PlLine(
            label: 'Booking return · ${b.bookingId}',
            amount: b.finalAmount.abs(),
          ),
        );
      }
    }

    // Expenses = closing Other Amount only (once). Not mixed with returns.
    final List<_PlLine> expenseLines = <_PlLine>[];
    double expenses = 0;
    for (final ClosingSession s in _closings) {
      for (final OtherAmount other in s.otherAmounts) {
        if (other.amount <= 0) continue;
        expenses += other.amount;
        final String desc = other.description.isEmpty
            ? 'Other expense'
            : other.description;
        expenseLines.add(
          _PlLine(
            label: '$desc · ${s.id} · ${formatDateTimeCompact(s.closedAt)}',
            amount: other.amount,
          ),
        );
      }
    }

    final double grossIncome =
        ticketIncome + foodIncome + otherIncome + bookingIncome;
    final double totalReturns = ticketReturns + foodReturns + otherReturns;
    final double netProfit = grossIncome - totalReturns - expenses;

    return _ProfitLossData(
      ticketIncome: ticketIncome,
      foodIncome: foodIncome,
      otherIncome: otherIncome,
      bookingIncome: bookingIncome,
      onlineIncome: onlineIncome,
      offlineIncome: offlineIncome,
      grossIncome: grossIncome,
      ticketReturns: ticketReturns,
      foodReturns: foodReturns,
      otherReturns: otherReturns,
      totalReturns: totalReturns,
      returnUnits: returnUnits,
      returnLines: returnLines,
      expenses: expenses,
      expenseLines: expenseLines,
      netProfit: netProfit,
      orderCount: _orders.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool showFilters = context.watch<ReportShellBridge>().showFilters;
    final _ProfitLossData data = _buildData();

    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Profit & Loss Report',
          subtitle:
              'Income from sales, Return Tickets deducted once, Expenses from closing Other Amount.',
          icon: Icons.trending_up,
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
              label: 'Income',
              value: 'PKR ${data.grossIncome.toStringAsFixed(0)}',
              icon: Icons.south_west,
              accent: const Color(0xFF2ED47A),
            ),
            ReportStatItem(
              label: 'Return Tickets',
              value: 'PKR ${data.totalReturns.toStringAsFixed(0)}',
              icon: Icons.undo_outlined,
              accent: const Color(0xFFFF6B6B),
            ),
            ReportStatItem(
              label: 'Expense',
              value: 'PKR ${data.expenses.toStringAsFixed(0)}',
              icon: Icons.money_off_outlined,
              accent: const Color(0xFFFFB155),
            ),
            ReportStatItem(
              label: 'Net Profit',
              value: 'PKR ${data.netProfit.toStringAsFixed(0)}',
              icon: Icons.account_balance_wallet_outlined,
              accent: data.netProfit >= 0
                  ? const Color(0xFF5CD6FF)
                  : const Color(0xFFFF6B6B),
            ),
          ],
        ),
        ReportActionBar(
          buildDocument: () => _buildDocument(data),
          controller: widget.controller,
          defaultType: 'Profit & Loss',
          totalAmount: data.netProfit,
          totalTickets: data.orderCount,
          supportsFilters: true,
        ),
        _sectionCard(
          context,
          title: 'Income',
          subtitle: data.grossIncome == 0
              ? 'No sales income in selected range'
              : 'Gross sales · Online PKR ${data.onlineIncome.toStringAsFixed(0)} · Offline PKR ${data.offlineIncome.toStringAsFixed(0)}',
          accent: const Color(0xFF2ED47A),
          rows: <_PlLine>[
            _PlLine(
              label: 'Ticket Booking Sales',
              amount: data.ticketIncome,
            ),
            _PlLine(label: 'Food POS Sales', amount: data.foodIncome),
            if (data.bookingIncome > 0)
              _PlLine(label: 'Ride Booking Sales', amount: data.bookingIncome),
            if (data.otherIncome > 0)
              _PlLine(label: 'Other Sales', amount: data.otherIncome),
          ],
          totalLabel: 'Total Income',
          total: data.grossIncome,
          emptyMessage:
              'Income is 0 — place Ticket Booking / Food POS orders in this date range (try Full Report).',
        ),
        _sectionCard(
          context,
          title: 'Return Tickets',
          subtitle: data.totalReturns == 0
              ? 'No ticket returns in selected range'
              : '${data.returnUnits} returned unit(s) · deducted once from profit',
          accent: const Color(0xFFFF6B6B),
          rows: <_PlLine>[
            if (data.ticketReturns > 0)
              _PlLine(
                label: 'Ticket Booking Returns',
                amount: data.ticketReturns,
              ),
            if (data.foodReturns > 0)
              _PlLine(label: 'Food POS Returns', amount: data.foodReturns),
            if (data.otherReturns > 0)
              _PlLine(label: 'Other Returns', amount: data.otherReturns),
            ...data.returnLines.take(50),
          ],
          totalLabel: 'Total Return Tickets',
          total: data.totalReturns,
          emptyMessage: 'No return tickets in this period.',
        ),
        _sectionCard(
          context,
          title: 'Expense',
          subtitle: data.expenses == 0
              ? 'No closing Other Amount expenses'
              : 'From closing Other Amount + description (not double-counted)',
          accent: const Color(0xFFFFB155),
          rows: data.expenseLines,
          totalLabel: 'Total Expense',
          total: data.expenses,
          emptyMessage:
              'No expenses. Add Other Amount with description on Logout Closing.',
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const ReportSectionTitle(
                title: 'Net Profit / Loss',
                subtitle: 'Income − Return Tickets − Expense',
              ),
              const SizedBox(height: 12),
              _summaryRow(
                context,
                'Total Income',
                data.grossIncome,
                color: const Color(0xFF2ED47A),
              ),
              _summaryRow(
                context,
                'Less: Return Tickets',
                -data.totalReturns,
                color: const Color(0xFFFF6B6B),
              ),
              _summaryRow(
                context,
                'Less: Expense',
                -data.expenses,
                color: const Color(0xFFFFB155),
              ),
              Divider(height: 20, color: AppUi.border(context)),
              _summaryRow(
                context,
                data.netProfit >= 0 ? 'Net Profit' : 'Net Loss',
                data.netProfit,
                color: data.netProfit >= 0
                    ? const Color(0xFF5CD6FF)
                    : const Color(0xFFFF6B6B),
                emphasize: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required Color accent,
    required List<_PlLine> rows,
    required String totalLabel,
    required double total,
    required String emptyMessage,
  }) {
    return ReportCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ReportSectionTitle(title: title, subtitle: subtitle),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            ReportEmptyState(message: emptyMessage, icon: Icons.inbox_outlined)
          else ...<Widget>[
            const Row(
              children: <Widget>[
                ReportTh('Particulars', flex: 5),
                ReportTh('Amount (PKR)', end: true, flex: 2),
              ],
            ),
            Divider(height: 16, color: AppUi.border(context)),
            ...rows.map(
              (_PlLine line) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: <Widget>[
                    ReportTd(
                      flex: 5,
                      Text(
                        line.label,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    ReportTd(
                      flex: 2,
                      end: true,
                      Text(
                        line.amount.toStringAsFixed(0),
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Divider(height: 18, thickness: 1.2, color: AppUi.border(context)),
            Row(
              children: <Widget>[
                ReportTd(
                  flex: 5,
                  Text(
                    totalLabel,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                ReportTd(
                  flex: 2,
                  end: true,
                  Text(
                    total.toStringAsFixed(0),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryRow(
    BuildContext context,
    String label,
    double amount, {
    Color? color,
    bool emphasize = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: emphasize ? FontWeight.w900 : FontWeight.w700,
                fontSize: emphasize ? 16 : 14,
              ),
            ),
          ),
          Text(
            'PKR ${amount.toStringAsFixed(0)}',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: emphasize ? 20 : 15,
              color: color ?? AppUi.ink(context),
            ),
          ),
        ],
      ),
    );
  }

  ReportDocument _buildDocument(_ProfitLossData data) {
    return ReportDocument(
      title: 'Profit & Loss Report',
      subtitle: '${_filters.periodLabel}${_filters.userScopeSuffix}',
      stats: <ReportStat>[
        ReportStat('Income', 'PKR ${data.grossIncome.toStringAsFixed(0)}'),
        ReportStat(
          'Return Tickets',
          'PKR ${data.totalReturns.toStringAsFixed(0)}',
        ),
        ReportStat('Expense', 'PKR ${data.expenses.toStringAsFixed(0)}'),
        ReportStat('Net Profit', 'PKR ${data.netProfit.toStringAsFixed(0)}'),
      ],
      sections: <ReportTableSection>[
        ReportTableSection(
          title: 'Income',
          headers: const <String>['Particulars', 'Amount (PKR)'],
          rows: <List<String>>[
            <String>[
              'Ticket Booking Sales',
              data.ticketIncome.toStringAsFixed(0),
            ],
            <String>['Food POS Sales', data.foodIncome.toStringAsFixed(0)],
            if (data.bookingIncome > 0)
              <String>[
                'Ride Booking Sales',
                data.bookingIncome.toStringAsFixed(0),
              ],
            <String>[
              'Online (memo)',
              data.onlineIncome.toStringAsFixed(0),
            ],
            <String>[
              'Offline (memo)',
              data.offlineIncome.toStringAsFixed(0),
            ],
            <String>['Total Income', data.grossIncome.toStringAsFixed(0)],
          ],
        ),
        ReportTableSection(
          title: 'Return Tickets',
          headers: const <String>['Particulars', 'Amount (PKR)'],
          rows: <List<String>>[
            <String>[
              'Ticket Booking Returns',
              data.ticketReturns.toStringAsFixed(0),
            ],
            <String>['Food POS Returns', data.foodReturns.toStringAsFixed(0)],
            <String>['Total Returns', data.totalReturns.toStringAsFixed(0)],
            ...data.returnLines.map(
              (_PlLine l) => <String>[l.label, l.amount.toStringAsFixed(0)],
            ),
          ],
        ),
        ReportTableSection(
          title: 'Expense',
          headers: const <String>['Particulars', 'Amount (PKR)'],
          rows: <List<String>>[
            ...data.expenseLines.map(
              (_PlLine l) => <String>[l.label, l.amount.toStringAsFixed(0)],
            ),
            <String>['Total Expense', data.expenses.toStringAsFixed(0)],
          ],
        ),
        ReportTableSection(
          title: 'Net Profit / Loss',
          headers: const <String>['Particulars', 'Amount (PKR)'],
          rows: <List<String>>[
            <String>['Income', data.grossIncome.toStringAsFixed(0)],
            <String>[
              'Less: Return Tickets',
              (-data.totalReturns).toStringAsFixed(0),
            ],
            <String>['Less: Expense', (-data.expenses).toStringAsFixed(0)],
            <String>['Net Profit', data.netProfit.toStringAsFixed(0)],
          ],
        ),
      ],
    );
  }
}

class _PlLine {
  const _PlLine({required this.label, required this.amount});

  final String label;
  final double amount;
}

class _ProfitLossData {
  const _ProfitLossData({
    required this.ticketIncome,
    required this.foodIncome,
    required this.otherIncome,
    required this.bookingIncome,
    required this.onlineIncome,
    required this.offlineIncome,
    required this.grossIncome,
    required this.ticketReturns,
    required this.foodReturns,
    required this.otherReturns,
    required this.totalReturns,
    required this.returnUnits,
    required this.returnLines,
    required this.expenses,
    required this.expenseLines,
    required this.netProfit,
    required this.orderCount,
  });

  final double ticketIncome;
  final double foodIncome;
  final double otherIncome;
  final double bookingIncome;
  final double onlineIncome;
  final double offlineIncome;
  final double grossIncome;
  final double ticketReturns;
  final double foodReturns;
  final double otherReturns;
  final double totalReturns;
  final int returnUnits;
  final List<_PlLine> returnLines;
  final double expenses;
  final List<_PlLine> expenseLines;
  final double netProfit;
  final int orderCount;
}
