import 'package:flutter/material.dart';
import 'package:parkpass/features/reports/report_form_dialog.dart';

import '../../core/services/report_export_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/order_record.dart';
import '../../models/report_entry.dart';
import '../../providers/app_controller.dart';
import 'report_action_bar.dart';
import 'report_layout.dart';

/// Reports screen — saved reports in an Order Report–style table.
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final List<ReportEntry> reports = controller.reports;
    // Ticket Booking / Food POS (incl. returns) live in orders — net of returns.
    final double total = controller.orders.fold<double>(
      0,
      (double value, OrderRecord order) => value + order.total,
    );
    final int totalTickets = controller.orders.fold<int>(
      0,
      (int value, OrderRecord order) => value + order.netUnitCount,
    );

    return ReportPageBody(
      children: <Widget>[
        // Register app-bar actions first so icons show immediately.
        ReportActionBar(
          buildDocument: () => _buildDocument(reports, total, totalTickets),
          controller: controller,
          defaultType: 'Daily',
          totalAmount: total,
          totalTickets: totalTickets < 0 ? 0 : totalTickets,
          onAddReport: () => showCreateReportForm(
            context,
            controller,
            totalAmount: total,
            totalTickets: totalTickets < 0 ? 0 : totalTickets,
          ),
        ),
        const ReportPageHeader(
          title: 'Reports & Sales',
          subtitle:
              'Live Ticket Booking / Food POS totals (returns reduce revenue).',
          icon: Icons.bar_chart_outlined,
        ),
        ReportStatsRow(
          items: <ReportStatItem>[
            ReportStatItem(
              label: 'Total Revenue',
              value: 'PKR ${total.toStringAsFixed(0)}',
              icon: Icons.payments_outlined,
              accent: const Color(0xFF2ED47A),
            ),
            ReportStatItem(
              label: 'Net Tickets',
              value: '$totalTickets',
              icon: Icons.confirmation_number_outlined,
              accent: const Color(0xFFFFB155),
            ),
            ReportStatItem(
              label: 'Saved Reports',
              value: '${reports.length}',
              icon: Icons.description_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
          ],
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ReportSectionTitle(
                title: 'Saved Reports',
                subtitle: reports.isEmpty
                    ? 'No reports saved yet'
                    : '${reports.length} records',
              ),
              const SizedBox(height: 12),
              if (reports.isEmpty)
                const ReportEmptyState(
                  message: 'Create one using Add Report in the app bar.',
                )
              else ...<Widget>[
                const Row(
                  children: <Widget>[
                    ReportTh('Title', flex: 3),
                    ReportTh('Type', flex: 2),
                    ReportTh('Period', flex: 3),
                    ReportTh('Tickets', flex: 1),
                    ReportTh('Amount', end: true, flex: 2),
                    ReportTh('Created', flex: 2),
                  ],
                ),
                Divider(height: 18, color: AppUi.border(context)),
                ...reports.map(
                  (ReportEntry report) => _reportRow(context, report),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _reportRow(BuildContext context, ReportEntry report) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              ReportTd(
                flex: 3,
                Text(
                  report.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ReportTd(flex: 2, Text(report.type)),
              ReportTd(
                flex: 3,
                Text(
                  report.periodLabel
                      .replaceAll('→', '-')
                      .replaceAll('–', '-'),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ReportTd(flex: 1, Text('${report.totalTickets}')),
              ReportTd(
                flex: 2,
                end: true,
                Text(
                  'PKR ${report.totalAmount.toStringAsFixed(0)}',
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              ReportTd(
                flex: 2,
                Text(
                  formatDateTimeCompact(report.createdAt),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (report.notes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  report.notes,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppUi.muted(context),
                  ),
                ),
              ),
            ),
          Divider(height: 12, color: AppUi.border(context)),
        ],
      ),
    );
  }

  ReportDocument _buildDocument(
    List<ReportEntry> reports,
    double total,
    int totalTickets,
  ) {
    return ReportDocument(
      title: 'Reports & Sales',
      subtitle: 'Saved reports overview',
      stats: <ReportStat>[
        ReportStat('Total Revenue', 'PKR ${total.toStringAsFixed(0)}'),
        ReportStat('Tickets Issued', '$totalTickets'),
        ReportStat('Saved Reports', '${reports.length}'),
      ],
      sections: <ReportTableSection>[
        ReportTableSection(
          title: 'Saved Reports',
          headers: const <String>[
            'ID',
            'Title',
            'Type',
            'Period',
            'Amount (PKR)',
            'Tickets',
            'Created',
          ],
          rows: reports
              .map(
                (ReportEntry r) => <String>[
                  r.id,
                  r.title,
                  r.type,
                  r.periodLabel.replaceAll('→', '-').replaceAll('–', '-'),
                  r.totalAmount.toStringAsFixed(0),
                  '${r.totalTickets}',
                  formatDateTimeCompact(r.createdAt),
                ],
              )
              .toList(),
        ),
      ],
    );
  }
}
