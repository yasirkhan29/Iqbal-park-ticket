import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../core/services/report_export_service.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../providers/app_controller.dart';
import '../../providers/store_settings_provider.dart';
import 'report_form_dialog.dart';
import 'report_layout.dart';

/// Toolbar with Generate / Print / PDF / Excel / Share actions.
class ReportActionBar extends StatefulWidget {
  const ReportActionBar({
    super.key,
    required this.buildDocument,
    required this.controller,
    this.defaultType = 'Daily',
    this.totalAmount,
    this.totalTickets,
  });

  final ReportDocument Function() buildDocument;
  final AppController controller;
  final String defaultType;
  final double? totalAmount;
  final int? totalTickets;

  @override
  State<ReportActionBar> createState() => _ReportActionBarState();
}

class _ReportActionBarState extends State<ReportActionBar> {
  bool _busy = false;

  Future<void> _run(Future<String?> Function(ReportDocument doc) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final ReportDocument doc = widget.buildDocument().copyWith(
        storeSettings: context.read<StoreSettingsProvider>().settingsOrFallback,
      );
      final String? message = await action(doc);
      if (mounted && message != null && message.isNotEmpty) {
        showGlassSnackBar(context, message);
      }
    } catch (e) {
      if (mounted) {
        showGlassSnackBar(context, 'Export failed: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _generate(ReportDocument doc) async {
    if (!mounted) return null;

    final ReportFormResult? form = await showReportFormDialog(
      context,
      dialogTitle: 'Generate Report',
      subtitle: 'Fill in the report details, then generate and save.',
      initialTitle: doc.title,
      initialType: widget.defaultType,
      initialPeriod: doc.subtitle,
      initialNotes: '',
      submitLabel: 'Generate & Save',
    );
    if (form == null || !mounted) return null;

    final ReportDocument customized = doc.copyWith(
      title: form.title,
      subtitle: form.periodLabel,
    );

    widget.controller.addReport(
      title: form.title,
      type: form.type,
      periodLabel: form.periodLabel,
      notes: form.notes,
      totalAmount: widget.totalAmount,
      totalTickets: widget.totalTickets,
    );

    final Uint8List bytes =
        await ReportExportService.buildPdfBytes(customized);
    if (!mounted) return null;

    await showGlassDialog<void>(
      context: context,
      builder: (BuildContext ctx) => GlassPane(
        padding: EdgeInsets.zero,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900, maxHeight: 720),
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.description_outlined, color: AppUi.ink(ctx)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        customized.title,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppUi.ink(ctx),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: AppUi.ink(ctx)),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(34),
                  ),
                  child: PdfPreview(
                    build: (PdfPageFormat format) async => bytes,
                    pdfFileName: '${customized.fileName}.pdf',
                    canChangeOrientation: false,
                    canChangePageFormat: false,
                    canDebug: false,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return 'Report "${form.title}" generated and saved.';
  }

  @override
  Widget build(BuildContext context) {
    return ReportCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ReportSectionTitle(
            title: 'Export & Share',
            subtitle: 'Generate, print, download or share this report.',
            trailing: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool narrow = constraints.maxWidth < 560;
              final List<Widget> actions = <Widget>[
                _action(
                  icon: Icons.auto_awesome_outlined,
                  label: narrow ? 'Generate' : 'Generate Report',
                  primary: true,
                  onTap: () => _run(_generate),
                ),
                _action(
                  icon: Icons.print_outlined,
                  label: 'Print',
                  onTap: () => _run((ReportDocument doc) async {
                    await ReportExportService.printReport(doc);
                    return null;
                  }),
                ),
                _action(
                  icon: Icons.picture_as_pdf_outlined,
                  label: 'PDF',
                  onTap: () => _run((ReportDocument doc) async {
                    await ReportExportService.savePdf(doc);
                    return 'PDF downloaded.';
                  }),
                ),
                _action(
                  icon: Icons.grid_on_outlined,
                  label: 'Excel',
                  onTap: () => _run((ReportDocument doc) async {
                    await ReportExportService.saveExcel(doc);
                    return 'Excel file downloaded.';
                  }),
                ),
                _action(
                  icon: Icons.share_outlined,
                  label: 'Share',
                  onTap: () => _run((ReportDocument doc) async {
                    final bool shared =
                        await ReportExportService.shareReport(doc);
                    return shared
                        ? null
                        : 'Sharing unavailable – PDF downloaded instead.';
                  }),
                ),
              ];

              return Row(
                children: <Widget>[
                  for (int i = 0; i < actions.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(child: actions[i]),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _action({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool primary = false,
  }) {
    return GlassButton(
      label: label,
      icon: icon,
      compact: true,
      expand: true,
      height: 36,
      tone: primary ? GlassButtonTone.primary : GlassButtonTone.secondary,
      onPressed: _busy ? null : onTap,
    );
  }
}
