import 'package:flutter/material.dart';

import '../../core/services/report_export_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/booking_record.dart';
import '../../models/report_entry.dart';
import '../../providers/app_controller.dart';
import 'report_action_bar.dart';
import 'report_form_dialog.dart';
import 'report_layout.dart';

/// Reports screen — saved reports in an Order Report–style table.
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final List<BookingRecord> bookings = controller.bookings;
    final List<ReportEntry> reports = controller.reports;
    final double total = bookings.fold<double>(
      0,
      (double value, BookingRecord booking) => value + booking.finalAmount,
    );
    final int totalTickets = bookings.fold<int>(
      0,
      (int value, BookingRecord booking) => value + booking.tickets.length,
    );

    return ReportPageBody(
      children: <Widget>[
        // Register app-bar actions first so icons show immediately.
        ReportActionBar(
          buildDocument: () => _buildDocument(reports, total, totalTickets),
          controller: controller,
          defaultType: 'Daily',
          totalAmount: total,
          totalTickets: totalTickets,
          onAddReport: () => showCreateReportForm(context, controller),
        ),
        const ReportPageHeader(
          title: 'Reports & Sales',
          subtitle:
              'Monitor ride revenue, performance and saved reports from one place.',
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
              label: 'Tickets Issued',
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
                    ReportTh('Period', flex: 2),
                    ReportTh('Tickets', flex: 1),
                    ReportTh('Amount', end: true, flex: 2),
                    ReportTh('Created', flex: 3),
                    SizedBox(width: 88),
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
              Expanded(
                flex: 3,
                child: Text(
                  report.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Expanded(flex: 2, child: Text(report.type)),
              Expanded(flex: 2, child: Text(report.periodLabel)),
              Expanded(flex: 1, child: Text('${report.totalTickets}')),
              Expanded(
                flex: 2,
                child: Text(
                  'PKR ${report.totalAmount.toStringAsFixed(0)}',
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(formatDateTime(report.createdAt)),
              ),
              SizedBox(
                width: 88,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    IconButton(
                      tooltip: 'Edit report',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      onPressed: () =>
                          showEditReportForm(context, controller, report),
                    ),
                    IconButton(
                      tooltip: 'Delete report',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: Color(0xFFFF6B6B),
                      ),
                      onPressed: () => _confirmDeleteReport(context, report),
                    ),
                  ],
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
                  r.periodLabel,
                  r.totalAmount.toStringAsFixed(0),
                  '${r.totalTickets}',
                  formatDateTime(r.createdAt),
                ],
              )
              .toList(),
        ),
      ],
    );
  }

  Future<void> _confirmDeleteReport(
    BuildContext context,
    ReportEntry report,
  ) async {
    final bool? confirmed = await showGlassConfirmDialog(
      context,
      title: 'Delete report?',
      message: '"${report.title}" will be permanently removed.',
      confirmLabel: 'Delete',
      destructive: true,
      icon: Icons.delete_outline,
    );
    if (confirmed != true) return;
    controller.deleteReport(report.id);
    if (context.mounted) {
      showGlassSnackBar(context, 'Report "${report.title}" deleted.');
    }
  }
}
