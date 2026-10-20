import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/report_export_service.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/app_enums.dart';
import '../../models/booking_record.dart';
import '../../models/order_record.dart';
import '../../providers/app_controller.dart';
import 'report_action_bar.dart';
import 'report_filters.dart';
import 'report_layout.dart';
import 'report_shell_bridge.dart';

/// Trial Balance – Debit / Credit ledger from sales, payments and returns.
class TrialBalanceReportScreen extends StatefulWidget {
  const TrialBalanceReportScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<TrialBalanceReportScreen> createState() =>
      _TrialBalanceReportScreenState();
}

class _TrialBalanceReportScreenState extends State<TrialBalanceReportScreen> {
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

  /// Builds a balanced debit/credit trial from orders + legacy bookings.
  _TrialBalanceData _buildBalance() {
    final Map<String, double> debit = <String, double>{};
    final Map<String, double> credit = <String, double>{};

    void addDebit(String account, double amount) {
      if (amount == 0) return;
      debit[account] = (debit[account] ?? 0) + amount;
    }

    void addCredit(String account, double amount) {
      if (amount == 0) return;
      credit[account] = (credit[account] ?? 0) + amount;
    }

    for (final OrderRecord o in _orders) {
      final String payAccount = 'Cash / ${o.paymentMethod.label}';
      final String salesAccount = o.source == OrderSource.foodPos
          ? 'Sales — Food POS'
          : o.source == OrderSource.ticketBooking
              ? 'Sales — Ticket Booking'
              : 'Sales — Orders';
      final String modeTag = o.isOfflineSale ? ' (Offline)' : ' (Online)';

      if (o.total >= 0) {
        addDebit('$payAccount$modeTag', o.total);
        addCredit('$salesAccount$modeTag', o.total);
      } else {
        final double abs = o.total.abs();
        addDebit('Sales Returns$modeTag', abs);
        addCredit('$payAccount$modeTag', abs);
      }
    }

    for (final BookingRecord b in _bookings) {
      final String payAccount = 'Cash / ${b.paymentMethod.label}';
      if (b.finalAmount >= 0) {
        addDebit(payAccount, b.finalAmount);
        addCredit('Sales — Ride Booking', b.finalAmount);
      } else {
        final double abs = b.finalAmount.abs();
        addDebit('Sales Returns', abs);
        addCredit(payAccount, abs);
      }
    }

    // Stable account order: payments first, then sales, then returns.
    final List<String> accounts = <String>{
      ...debit.keys,
      ...credit.keys,
    }.toList()
      ..sort((String a, String b) {
        int rank(String name) {
          if (name.startsWith('Cash /')) return 0;
          if (name.startsWith('Sales —')) return 1;
          if (name.startsWith('Sales Returns')) return 2;
          return 3;
        }

        final int ra = rank(a);
        final int rb = rank(b);
        if (ra != rb) return ra.compareTo(rb);
        return a.compareTo(b);
      });

    final List<_TrialRow> rows = accounts
        .map(
          (String account) => _TrialRow(
            account: account,
            debit: debit[account] ?? 0,
            credit: credit[account] ?? 0,
          ),
        )
        .where((_TrialRow r) => r.debit != 0 || r.credit != 0)
        .toList();

    final double totalDebit =
        rows.fold<double>(0, (double s, _TrialRow r) => s + r.debit);
    final double totalCredit =
        rows.fold<double>(0, (double s, _TrialRow r) => s + r.credit);

    return _TrialBalanceData(
      rows: rows,
      totalDebit: totalDebit,
      totalCredit: totalCredit,
      orderCount: _orders.length,
      bookingCount: _bookings.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool showFilters = context.watch<ReportShellBridge>().showFilters;
    final _TrialBalanceData data = _buildBalance();
    final double difference = data.totalDebit - data.totalCredit;
    final bool balanced = difference.abs() < 0.005;

    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Trial Balance Report',
          subtitle:
              'Debit / Credit from Ticket Booking, Food POS and payments. Totals must match.',
          icon: Icons.account_balance_outlined,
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
              label: 'Accounts',
              value: '${data.rows.length}',
              icon: Icons.list_alt_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
            ReportStatItem(
              label: 'Total Debit',
              value: 'PKR ${data.totalDebit.toStringAsFixed(0)}',
              icon: Icons.south_west,
              accent: const Color(0xFFFFB155),
            ),
            ReportStatItem(
              label: 'Total Credit',
              value: 'PKR ${data.totalCredit.toStringAsFixed(0)}',
              icon: Icons.north_east,
              accent: const Color(0xFF2ED47A),
            ),
            ReportStatItem(
              label: balanced ? 'Balanced' : 'Difference',
              value: balanced
                  ? 'OK'
                  : 'PKR ${difference.toStringAsFixed(0)}',
              icon: balanced
                  ? Icons.verified_outlined
                  : Icons.warning_amber_outlined,
              accent: balanced
                  ? const Color(0xFF2ED47A)
                  : const Color(0xFFFF6B6B),
            ),
          ],
        ),
        ReportActionBar(
          buildDocument: () => _buildDocument(data),
          controller: widget.controller,
          defaultType: 'Trial Balance',
          totalAmount: data.totalDebit,
          totalTickets: data.orderCount + data.bookingCount,
          supportsFilters: true,
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ReportSectionTitle(
                title: 'Trial Balance',
                subtitle: data.rows.isEmpty
                    ? 'No sales in selected range'
                    : '${data.orderCount} orders'
                        '${data.bookingCount > 0 ? ' · ${data.bookingCount} bookings' : ''}'
                        ' · ${_filters.periodLabel}',
              ),
              const SizedBox(height: 12),
              if (data.rows.isEmpty)
                const ReportEmptyState(
                  message:
                      'No trial balance rows yet. Place Ticket Booking / Food POS orders in this date range, then refresh.',
                  icon: Icons.account_balance_outlined,
                )
              else ...<Widget>[
                const Row(
                  children: <Widget>[
                    ReportTh('Account', flex: 4),
                    ReportTh('Debit (PKR)', end: true, flex: 2),
                    ReportTh('Credit (PKR)', end: true, flex: 2),
                  ],
                ),
                Divider(height: 16, color: AppUi.border(context)),
                ...data.rows.map((_TrialRow row) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: <Widget>[
                        ReportTd(
                          flex: 4,
                          Text(
                            row.account,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        ReportTd(
                          flex: 2,
                          end: true,
                          Text(
                            row.debit == 0
                                ? '—'
                                : row.debit.toStringAsFixed(0),
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: row.debit == 0
                                  ? AppUi.muted(context)
                                  : null,
                            ),
                          ),
                        ),
                        ReportTd(
                          flex: 2,
                          end: true,
                          Text(
                            row.credit == 0
                                ? '—'
                                : row.credit.toStringAsFixed(0),
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: row.credit == 0
                                  ? AppUi.muted(context)
                                  : const Color(0xFF2ED47A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                Divider(height: 18, thickness: 1.2, color: AppUi.border(context)),
                Row(
                  children: <Widget>[
                    const ReportTd(
                      flex: 4,
                      Text(
                        'Total',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                    ReportTd(
                      flex: 2,
                      end: true,
                      Text(
                        data.totalDebit.toStringAsFixed(0),
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                    ReportTd(
                      flex: 2,
                      end: true,
                      Text(
                        data.totalCredit.toStringAsFixed(0),
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF2ED47A),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: alpha(
                      balanced
                          ? const Color(0xFF2ED47A)
                          : const Color(0xFFFF6B6B),
                      0.12,
                    ),
                    border: Border.all(
                      color: balanced
                          ? const Color(0xFF2ED47A)
                          : const Color(0xFFFF6B6B),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        balanced
                            ? Icons.verified_outlined
                            : Icons.warning_amber_rounded,
                        color: balanced
                            ? const Color(0xFF2ED47A)
                            : const Color(0xFFFF6B6B),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          balanced
                              ? 'Trial balance is balanced (Debit = Credit).'
                              : 'Out of balance by PKR ${difference.abs().toStringAsFixed(0)}. Check sales and returns.',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  ReportDocument _buildDocument(_TrialBalanceData data) {
    final double difference = data.totalDebit - data.totalCredit;
    return ReportDocument(
      title: 'Trial Balance Report',
      subtitle: '${_filters.periodLabel}${_filters.userScopeSuffix}',
      stats: <ReportStat>[
        ReportStat('Accounts', '${data.rows.length}'),
        ReportStat('Orders', '${data.orderCount}'),
        ReportStat('Total Debit', 'PKR ${data.totalDebit.toStringAsFixed(0)}'),
        ReportStat('Total Credit', 'PKR ${data.totalCredit.toStringAsFixed(0)}'),
        ReportStat(
          'Status',
          difference.abs() < 0.005
              ? 'Balanced'
              : 'Difference PKR ${difference.toStringAsFixed(0)}',
        ),
      ],
      sections: <ReportTableSection>[
        ReportTableSection(
          title: 'Trial Balance',
          headers: const <String>['Account', 'Debit (PKR)', 'Credit (PKR)'],
          rows: <List<String>>[
            ...data.rows.map(
              (_TrialRow r) => <String>[
                r.account,
                r.debit == 0 ? '' : r.debit.toStringAsFixed(0),
                r.credit == 0 ? '' : r.credit.toStringAsFixed(0),
              ],
            ),
            <String>[
              'Total',
              data.totalDebit.toStringAsFixed(0),
              data.totalCredit.toStringAsFixed(0),
            ],
          ],
        ),
      ],
    );
  }
}

class _TrialRow {
  const _TrialRow({
    required this.account,
    required this.debit,
    required this.credit,
  });

  final String account;
  final double debit;
  final double credit;
}

class _TrialBalanceData {
  const _TrialBalanceData({
    required this.rows,
    required this.totalDebit,
    required this.totalCredit,
    required this.orderCount,
    required this.bookingCount,
  });

  final List<_TrialRow> rows;
  final double totalDebit;
  final double totalCredit;
  final int orderCount;
  final int bookingCount;
}
