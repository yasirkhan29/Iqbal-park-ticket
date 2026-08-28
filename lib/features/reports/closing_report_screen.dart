import 'package:flutter/material.dart';

import '../../core/services/report_export_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/branch.dart';
import '../../models/closing_session.dart';
import '../../models/denomination.dart';
import '../../models/order_record.dart';
import '../../providers/app_controller.dart';
import 'report_action_bar.dart';
import 'report_filters.dart';
import 'report_layout.dart';

/// Closing Report – shift closings with denomination breakdown and variance.
class ClosingReportScreen extends StatefulWidget {
  const ClosingReportScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<ClosingReportScreen> createState() => _ClosingReportScreenState();
}

class _ClosingReportScreenState extends State<ClosingReportScreen> {
  late ReportFilterState _filters;

  @override
  void initState() {
    super.initState();
    _filters = ReportFilterState.today();
  }

  AppController get controller => widget.controller;

  List<ClosingSession> get _sessions {
    final DateTime from = DateTime(
      _filters.from.year,
      _filters.from.month,
      _filters.from.day,
    );
    final DateTime to = DateTime(
      _filters.to.year,
      _filters.to.month,
      _filters.to.day,
      23,
      59,
      59,
    );
    return controller.allClosings.where((ClosingSession s) {
      return !s.closedAt.isBefore(from) && !s.closedAt.isAfter(to);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final List<ClosingSession> sessions = _sessions;
    final double counted = sessions.fold<double>(
      0,
      (double a, ClosingSession s) => a + s.countedTotal,
    );
    final double otherTotal = sessions.fold<double>(
      0,
      (double a, ClosingSession s) => a + s.otherTotal,
    );
    final double varianceTotal = counted -
        sessions.fold<double>(
          0,
          (double a, ClosingSession s) => a + _expectedFor(s),
        );
    double onlineTotal = 0;
    double offlineTotal = 0;
    for (final ClosingSession s in sessions) {
      final (double on, double off) = _onlineOfflineFor(s);
      onlineTotal += on;
      offlineTotal += off;
    }

    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Closing Report',
          subtitle:
              'Shift closings with Other Amount, Online/Offline sales, and variance.',
          icon: Icons.savings_outlined,
        ),
        ReportDateRangeBar(
          filters: _filters,
          onChanged: (ReportFilterState s) => setState(() => _filters = s),
        ),
        ReportStatsRow(
          items: <ReportStatItem>[
            ReportStatItem(
              label: 'Closings',
              value: '${sessions.length}',
              icon: Icons.event_available_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
            ReportStatItem(
              label: 'Counted Cash',
              value: 'PKR ${counted.toStringAsFixed(0)}',
              icon: Icons.payments_outlined,
              accent: const Color(0xFF2ED47A),
            ),
            ReportStatItem(
              label: 'Other Amount',
              value: 'PKR ${otherTotal.toStringAsFixed(0)}',
              icon: Icons.add_card_outlined,
              accent: const Color(0xFFAF7CFF),
            ),
            ReportStatItem(
              label: 'Online Sales',
              value: 'PKR ${onlineTotal.toStringAsFixed(0)}',
              icon: Icons.cloud_done_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
            if (offlineTotal > 0)
              ReportStatItem(
                label: 'Offline Sales',
                value: 'PKR ${offlineTotal.toStringAsFixed(0)}',
                icon: Icons.cloud_off_outlined,
                accent: const Color(0xFFFFB155),
              ),
            ReportStatItem(
              label: 'Net Variance',
              value: 'PKR ${varianceTotal.toStringAsFixed(0)}',
              icon: Icons.balance_outlined,
              accent: varianceTotal == 0
                  ? const Color(0xFF2ED47A)
                  : varianceTotal > 0
                      ? const Color(0xFF5CD6FF)
                      : const Color(0xFFFF6B6B),
            ),
          ],
        ),
        ReportActionBar(
          buildDocument: () => _buildDocument(
            sessions,
            counted,
            otherTotal,
            onlineTotal,
            offlineTotal,
          ),
          controller: controller,
          defaultType: 'Closing',
          totalAmount: counted,
          totalTickets: 0,
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ReportSectionTitle(
                title: 'Closing Sessions',
                subtitle: sessions.isEmpty
                    ? 'No closings in selected range'
                    : '${sessions.length} sessions · ${_filters.periodLabel}',
              ),
              const SizedBox(height: 12),
              if (sessions.isEmpty)
                const ReportEmptyState(
                  message:
                      'No closings recorded yet. Log out and record a closing to see it here.',
                  icon: Icons.savings_outlined,
                )
              else
                ...sessions.map(
                  (ClosingSession s) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _sessionCard(context, s),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  double _expectedFor(ClosingSession s) {
    if (s.saleAmount > 0) return s.saleAmount;

    return controller.allOrders
        .where(
          (OrderRecord o) =>
              o.userId == s.userId &&
              !o.createdAt.isBefore(s.openedAt) &&
              !o.createdAt.isAfter(s.closedAt),
        )
        .fold<double>(0, (double a, OrderRecord o) => a + o.total);
  }

  (double online, double offline) _onlineOfflineFor(ClosingSession s) {
    double online = 0;
    double offline = 0;
    for (final OrderRecord o in controller.allOrders) {
      if (o.userId != s.userId) continue;
      if (o.createdAt.isBefore(s.openedAt) || o.createdAt.isAfter(s.closedAt)) {
        continue;
      }
      if (o.isOfflineSale) {
        offline += o.total;
      } else {
        online += o.total;
      }
    }
    return (online, offline);
  }

  ReportDocument _buildDocument(
    List<ClosingSession> sessions,
    double counted,
    double otherTotal,
    double onlineTotal,
    double offlineTotal,
  ) {
    return ReportDocument(
      title: 'Closing Report',
      subtitle: _filters.periodLabel,
      stats: <ReportStat>[
        ReportStat('Closings', '${sessions.length}'),
        ReportStat('Counted Cash', 'PKR ${counted.toStringAsFixed(0)}'),
        ReportStat('Other Amount', 'PKR ${otherTotal.toStringAsFixed(0)}'),
        ReportStat('Online Sales', 'PKR ${onlineTotal.toStringAsFixed(0)}'),
        if (offlineTotal > 0)
          ReportStat('Offline Sales', 'PKR ${offlineTotal.toStringAsFixed(0)}'),
      ],
      sections: <ReportTableSection>[
        ReportTableSection(
          title: 'Closings',
          headers: const <String>[
            'ID',
            'User',
            'Opened',
            'Closed',
            'Counted (PKR)',
            'Other (PKR)',
            'Online (PKR)',
            'Offline (PKR)',
            'System (PKR)',
            'Variance (PKR)',
            'Description',
          ],
          rows: sessions.map((ClosingSession s) {
            final double expected = _expectedFor(s);
            final (double online, double offline) = _onlineOfflineFor(s);
            return <String>[
              s.id,
              s.userName,
              formatDateTime(s.openedAt),
              formatDateTime(s.closedAt),
              s.countedTotal.toStringAsFixed(0),
              s.otherTotal.toStringAsFixed(0),
              online.toStringAsFixed(0),
              offline.toStringAsFixed(0),
              expected.toStringAsFixed(0),
              (s.countedTotal - expected).toStringAsFixed(0),
              s.notes,
            ];
          }).toList(),
        ),
        ReportTableSection(
          title: 'Other Amount Detail',
          headers: const <String>[
            'Closing',
            'Description',
            'Amount (PKR)',
          ],
          rows: <List<String>>[
            for (final ClosingSession s in sessions)
              for (final OtherAmount o in s.otherAmounts)
                <String>[
                  s.id,
                  o.description.isEmpty ? 'Other' : o.description,
                  o.amount.toStringAsFixed(0),
                ],
          ],
        ),
        ReportTableSection(
          title: 'Denomination Breakdown',
          headers: const <String>[
            'Closing',
            'Denomination',
            'Count',
            'Total (PKR)',
          ],
          rows: <List<String>>[
            for (final ClosingSession s in sessions) ...<List<String>>[
              for (final DenominationCount c in s.counts)
                <String>[
                  s.id,
                  'Rs ${c.value}',
                  '${c.count}',
                  c.total.toStringAsFixed(0),
                ],
              for (final OtherAmount o in s.otherAmounts)
                <String>[
                  s.id,
                  o.description.isEmpty
                      ? 'Other'
                      : 'Other (${o.description})',
                  '',
                  o.amount.toStringAsFixed(0),
                ],
            ],
          ],
        ),
      ],
    );
  }

  Widget _sessionCard(BuildContext context, ClosingSession s) {
    final double expected = _expectedFor(s);
    final double variance = s.countedTotal - expected;
    final Branch branch = controller.branches.firstWhere(
      (Branch b) => b.id == s.branchId,
      orElse: () => controller.branches.first,
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: AppUi.fill(context),
        border: Border.all(color: AppUi.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: alpha(const Color(0xFF2ED47A), 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.savings_outlined,
                  color: Color(0xFF2ED47A),
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${s.id} · ${s.userName}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      branch.name,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppUi.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: variance == 0
                    ? 'Balanced'
                    : variance > 0
                        ? 'Over +${variance.toStringAsFixed(0)}'
                        : 'Short ${variance.toStringAsFixed(0)}',
                color: variance == 0
                    ? const Color(0xFF2ED47A)
                    : variance > 0
                        ? const Color(0xFF5CD6FF)
                        : const Color(0xFFFF6B6B),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Opened ${formatDateTime(s.openedAt)}  ·  Closed ${formatDateTime(s.closedAt)}',
            style: TextStyle(fontSize: 12, color: AppUi.muted(context)),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final int cols = c.maxWidth > 700 ? 3 : 2;
              final double gap = 8;
              final double w = (c.maxWidth - gap * (cols - 1)) / cols;
              final (double online, double offline) = _onlineOfflineFor(s);
              final List<(String, String)> pairs = <(String, String)>[
                ('Counted Cash', 'PKR ${s.countedTotal.toStringAsFixed(0)}'),
                ('Other Amount', 'PKR ${s.otherTotal.toStringAsFixed(0)}'),
                ('Online Sales', 'PKR ${online.toStringAsFixed(0)}'),
                if (offline > 0)
                  ('Offline Sales', 'PKR ${offline.toStringAsFixed(0)}'),
                ('System Sales', 'PKR ${expected.toStringAsFixed(0)}'),
                ('Variance', 'PKR ${variance.toStringAsFixed(0)}'),
              ];
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: pairs
                    .map(
                      ((String, String) p) => SizedBox(
                        width: w,
                        child: _metricTile(context, p.$1, p.$2),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          if (s.otherAmounts.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            const Text(
              'Other Amount',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            const SizedBox(height: 8),
            ...s.otherAmounts.map((OtherAmount o) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: alpha(const Color(0xFFAF7CFF), 0.10),
                    border: Border.all(color: AppUi.border(context)),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          o.description.isEmpty
                              ? 'Other'
                              : o.description,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        'PKR ${o.amount.toStringAsFixed(0)}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
          const SizedBox(height: 12),
          const Text(
            'Denomination Breakdown',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: s.counts.map((DenominationCount c) {
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: AppUi.fill(context),
                  border: Border.all(color: AppUi.border(context)),
                ),
                child: Text(
                  'Rs ${c.value} x ${c.count} = ${c.total.toStringAsFixed(0)}',
                  style: const TextStyle(fontSize: 12),
                ),
              );
            }).toList(),
          ),
          if (s.notes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'Description: ${s.notes}',
              style: TextStyle(
                fontStyle: FontStyle.italic,
                color: AppUi.muted(context),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metricTile(BuildContext context, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppUi.fillStrong(context),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(fontSize: 11, color: AppUi.muted(context)),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
