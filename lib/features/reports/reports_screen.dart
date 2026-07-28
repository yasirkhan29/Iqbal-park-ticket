import 'package:flutter/material.dart';

import '../../core/services/report_export_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/booking_record.dart';
import '../../models/report_entry.dart';
import '../../models/ride_info.dart';
import '../../models/ride_sale.dart';
import '../../providers/app_controller.dart';
import 'report_action_bar.dart';
import 'report_form_dialog.dart';
import 'report_layout.dart';

/// Legacy "Reports" screen (ride revenue + saved report templates).
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final List<BookingRecord> bookings = controller.bookings;
    final List<RideInfo> rides = controller.rides;
    final List<ReportEntry> reports = controller.reports;
    final List<RideSale> sales = _rideSales(bookings, rides);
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
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Expanded(
              child: ReportPageHeader(
                title: 'Reports & Sales',
                subtitle:
                    'Monitor ride revenue, performance and saved reports from one place.',
                icon: Icons.bar_chart_outlined,
              ),
            ),
            const SizedBox(width: 12),
            GlassButton(
              label: 'Add Report',
              icon: Icons.note_add_outlined,
              onPressed: () => showCreateReportForm(context, controller),
            ),
          ],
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
        ReportActionBar(
          buildDocument: () =>
              _buildDocument(sales, reports, total, totalTickets),
          controller: controller,
          defaultType: 'Daily',
          totalAmount: total,
          totalTickets: totalTickets,
        ),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool stacked = constraints.maxWidth < 1080;
            final Widget revenue = _buildRevenueCard(sales);
            final Widget saved = _buildSavedReports(context, reports);
            if (stacked) {
              return Column(
                children: <Widget>[
                  revenue,
                  const SizedBox(height: 14),
                  saved,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: revenue),
                const SizedBox(width: 14),
                Expanded(child: saved),
              ],
            );
          },
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const ReportSectionTitle(
                title: 'Report Templates',
                subtitle: 'Quick-start forms for common report types',
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints c) {
                  final int cols = c.maxWidth > 900
                      ? 3
                      : c.maxWidth > 560
                          ? 2
                          : 1;
                  final double gap = 12;
                  final double w = cols == 1
                      ? c.maxWidth
                      : (c.maxWidth - gap * (cols - 1)) / cols;
                  final List<_TemplateSpec> templates = <_TemplateSpec>[
                    _TemplateSpec(
                      title: 'Daily Report',
                      subtitle:
                          'Cash, tickets, ride sales and payment summary',
                      onTap: () => showCreateReportForm(
                        context,
                        controller,
                        initialTitle: 'Daily Operations Report',
                        initialType: 'Daily',
                        initialPeriod: 'Today',
                        initialNotes: 'Daily summary.',
                      ),
                    ),
                    _TemplateSpec(
                      title: 'Monthly Report',
                      subtitle:
                          'Revenue, trend and ride performance comparison',
                      onTap: () => showCreateReportForm(
                        context,
                        controller,
                        initialTitle: 'Monthly Performance Report',
                        initialType: 'Monthly',
                        initialPeriod: 'Current Month',
                        initialNotes: 'Monthly review.',
                      ),
                    ),
                    _TemplateSpec(
                      title: 'Refund / Void Report',
                      subtitle:
                          'Track cancelled bookings and exception handling',
                      onTap: () => showCreateReportForm(
                        context,
                        controller,
                        initialTitle: 'Refund and Void Report',
                        initialType: 'Operations',
                        initialPeriod: 'Custom Range',
                        initialNotes: 'Prepared for operations review.',
                      ),
                    ),
                  ];
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: templates
                        .map(
                          (_TemplateSpec t) => SizedBox(
                            width: w,
                            child: _TemplateCard(
                              title: t.title,
                              subtitle: t.subtitle,
                              onTap: t.onTap,
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  ReportDocument _buildDocument(
    List<RideSale> sales,
    List<ReportEntry> reports,
    double total,
    int totalTickets,
  ) {
    return ReportDocument(
      title: 'Reports & Sales',
      subtitle: 'Ride revenue and saved reports overview',
      stats: <ReportStat>[
        ReportStat('Total Revenue', 'PKR ${total.toStringAsFixed(0)}'),
        ReportStat('Tickets Issued', '$totalTickets'),
        ReportStat('Saved Reports', '${reports.length}'),
      ],
      sections: <ReportTableSection>[
        ReportTableSection(
          title: 'Revenue Breakdown',
          headers: const <String>['Ride', 'Revenue (PKR)'],
          rows: sales
              .map(
                (RideSale s) => <String>[s.name, s.amount.toStringAsFixed(0)],
              )
              .toList(),
        ),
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

  Widget _buildRevenueCard(List<RideSale> sales) {
    return ReportCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ReportSectionTitle(
            title: 'Revenue Breakdown',
            subtitle: sales.isEmpty ? 'No ride sales yet' : '${sales.length} rides',
          ),
          const SizedBox(height: 12),
          if (sales.isEmpty)
            const ReportEmptyState(message: 'No revenue data available.')
          else
            ...sales.map(
              (RideSale sale) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: RevenueBar(
                  name: sale.name,
                  amount: sale.amount,
                  max: sale.max,
                  color: sale.color,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSavedReports(BuildContext context, List<ReportEntry> reports) {
    return ReportCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ReportSectionTitle(
            title: 'Saved Reports',
            subtitle: reports.isEmpty
                ? 'No reports saved yet'
                : '${reports.length} saved',
          ),
          const SizedBox(height: 12),
          if (reports.isEmpty)
            const ReportEmptyState(
              message: 'Create one using Add Report or a template below.',
            )
          else
            ...reports.map(
              (ReportEntry report) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: alpha(Colors.white, 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: alpha(Colors.white, 0.12)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            report.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        StatusPill(
                          label: report.type,
                          color: const Color(0xFF5CD6FF),
                        ),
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
                          onPressed: () =>
                              _confirmDeleteReport(context, report),
                        ),
                      ],
                    ),
                    Text(
                      '${report.periodLabel} · ${formatDateTime(report.createdAt)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xB3FFFFFF),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: InfoPill(
                            icon: Icons.payments_outlined,
                            label:
                                'PKR ${report.totalAmount.toStringAsFixed(0)}',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InfoPill(
                            icon: Icons.confirmation_number_outlined,
                            label: '${report.totalTickets} tickets',
                          ),
                        ),
                      ],
                    ),
                    if (report.notes.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(report.notes),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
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

  List<RideSale> _rideSales(
    List<BookingRecord> bookings,
    List<RideInfo> rides,
  ) {
    final Map<String, double> totals = <String, double>{};
    final Map<String, Color> colors = <String, Color>{
      for (final RideInfo ride in rides) ride.name: ride.accent,
    };

    for (final RideInfo ride in rides) {
      totals[ride.name] = 0;
    }

    for (final BookingRecord booking in bookings) {
      totals.update(
        booking.rideName,
        (double value) => value + booking.finalAmount,
        ifAbsent: () => booking.finalAmount,
      );
      colors.putIfAbsent(
        booking.rideName,
        () => const Color(0xFF5CD6FF),
      );
    }

    final double maxValue = totals.values.isEmpty
        ? 0
        : totals.values.reduce((double a, double b) => a > b ? a : b);
    return totals.entries
        .map(
          (MapEntry<String, double> entry) => RideSale(
            name: entry.key,
            amount: entry.value,
            color: colors[entry.key] ?? const Color(0xFF5CD6FF),
            max: maxValue,
          ),
        )
        .toList()
      ..sort((RideSale a, RideSale b) => b.amount.compareTo(a.amount));
  }
}

class _TemplateSpec {
  const _TemplateSpec({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: alpha(Colors.white, 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: alpha(Colors.white, 0.14)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
