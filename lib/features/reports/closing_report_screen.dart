import 'package:flutter/material.dart';

import '../../core/services/report_export_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/branch.dart';
import '../../models/closing_session.dart';
import '../../models/denomination.dart';
import '../../models/order_record.dart';
import '../../providers/app_controller.dart';
import 'report_action_bar.dart';
import 'report_layout.dart';

/// Closing Report – shift closings with denomination breakdown and variance.
class ClosingReportScreen extends StatelessWidget {
  const ClosingReportScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final List<ClosingSession> sessions = controller.closings;
    final double counted = sessions.fold<double>(
      0,
      (double a, ClosingSession s) => a + s.countedTotal,
    );
    final double expectedTotal = sessions.fold<double>(
      0,
      (double a, ClosingSession s) => a + _expectedFor(s),
    );
    final double varianceTotal = counted - expectedTotal;

    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Closing Report',
          subtitle:
              'Shift closing entries with counted cash by denomination and system variance.',
          icon: Icons.savings_outlined,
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
              label: 'System Sales',
              value: 'PKR ${expectedTotal.toStringAsFixed(0)}',
              icon: Icons.point_of_sale_outlined,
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
          buildDocument: _buildDocument,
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
                    ? 'No closings recorded yet'
                    : '${sessions.length} recorded sessions',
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

    return controller.orders
        .where(
          (OrderRecord o) =>
              o.userId == s.userId &&
              !o.createdAt.isBefore(s.openedAt) &&
              !o.createdAt.isAfter(s.closedAt),
        )
        .fold<double>(0, (double a, OrderRecord o) => a + o.total);
  }

  ReportDocument _buildDocument() {
    final List<ClosingSession> sessions = controller.closings;
    final double counted = sessions.fold<double>(
      0,
      (double a, ClosingSession s) => a + s.countedTotal,
    );

    return ReportDocument(
      title: 'Closing Report',
      subtitle: 'All recorded shift closings',
      stats: <ReportStat>[
        ReportStat('Closings', '${sessions.length}'),
        ReportStat('Counted Cash', 'PKR ${counted.toStringAsFixed(0)}'),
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
            'System (PKR)',
            'Variance (PKR)',
          ],
          rows: sessions.map((ClosingSession s) {
            final double expected = _expectedFor(s);
            return <String>[
              s.id,
              s.userName,
              formatDateTime(s.openedAt),
              formatDateTime(s.closedAt),
              s.countedTotal.toStringAsFixed(0),
              expected.toStringAsFixed(0),
              (s.countedTotal - expected).toStringAsFixed(0),
            ];
          }).toList(),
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
              for (final double amount in s.otherAmounts)
                <String>[
                  s.id,
                  'Other',
                  '',
                  amount.toStringAsFixed(0),
                ],
            ],
          ],
        ),
      ],
    );
  }

  Future<void> _deleteClosing(BuildContext context, ClosingSession s) async {
    final bool? confirmed = await showGlassConfirmDialog(
      context,
      title: 'Delete closing?',
      message:
          'Closing ${s.id} by ${s.userName} (PKR ${s.countedTotal.toStringAsFixed(0)}) will be permanently removed.',
      confirmLabel: 'Delete',
      destructive: true,
      icon: Icons.delete_outline,
    );
    if (confirmed != true) return;
    controller.deleteClosing(s.id);
    if (context.mounted) {
      showGlassSnackBar(context, 'Closing ${s.id} deleted.');
    }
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
              IconButton(
                tooltip: 'Delete closing',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: Color(0xFFFF6B6B),
                ),
                onPressed: () => _deleteClosing(context, s),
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
              final int cols = c.maxWidth > 700 ? 4 : 2;
              final double gap = 8;
              final double w =
                  (c.maxWidth - gap * (cols - 1)) / cols;
              final List<(String, String)> pairs = <(String, String)>[
                ('Counted Cash', 'PKR ${s.countedTotal.toStringAsFixed(0)}'),
                ('System Sales', 'PKR ${expected.toStringAsFixed(0)}'),
                ('Variance', 'PKR ${variance.toStringAsFixed(0)}'),
                ('Notes Count', '${s.totalNoteCount}'),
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
          const SizedBox(height: 12),
          const Text(
            'Denomination Breakdown',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              ...s.counts.map((DenominationCount c) {
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: AppUi.fill(context),
                    border: Border.all(color: AppUi.border(context)),
                  ),
                  child: Text(
                    'Rs ${c.value} × ${c.count} = ${c.total.toStringAsFixed(0)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                );
              }),
              ...s.otherAmounts.map((double amount) {
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: AppUi.fill(context),
                    border: Border.all(color: AppUi.border(context)),
                  ),
                  child: Text(
                    'Other = ${amount.toStringAsFixed(0)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                );
              }),
            ],
          ),
          if (s.notes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'Note: ${s.notes}',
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
