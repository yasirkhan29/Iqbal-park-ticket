import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../core/services/report_export_service.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../providers/app_controller.dart';
import '../../providers/store_settings_provider.dart';
import 'report_form_dialog.dart';
import 'report_shell_bridge.dart';

/// Registers report export actions with the shell app bar (no in-page toolbar).
class ReportActionBar extends StatefulWidget {
  const ReportActionBar({
    super.key,
    required this.buildDocument,
    required this.controller,
    this.defaultType = 'Daily',
    this.totalAmount,
    this.totalTickets,
    this.supportsFilters = false,
    this.onAddReport,
  });

  final ReportDocument Function() buildDocument;
  final AppController controller;
  final String defaultType;
  final double? totalAmount;
  final int? totalTickets;
  final bool supportsFilters;

  /// When set, shell app bar shows an Add Report icon (beside connectivity).
  final VoidCallback? onAddReport;

  @override
  State<ReportActionBar> createState() => _ReportActionBarState();
}

class _ReportActionBarState extends State<ReportActionBar> {
  ReportShellBridge? _bridge;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bridge = context.read<ReportShellBridge>();
    _register();
  }

  @override
  void didUpdateWidget(covariant ReportActionBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _register();
  }

  @override
  void dispose() {
    _bridge?.clear(this);
    super.dispose();
  }

  void _register() {
    _bridge?.configure(
      owner: this,
      supportsFilters: widget.supportsFilters,
      onAction: _handleAction,
      // Stable tear-off — avoids rebuild loops from a new closure each build.
      onAddReport: widget.onAddReport == null ? null : _handleAddReport,
    );
  }

  void _handleAddReport() {
    widget.onAddReport?.call();
  }

  Future<void> _handleAction(String action) async {
    final ReportShellBridge? bridge = _bridge;
    if (bridge == null || bridge.busy || !mounted) return;
    bridge.setBusy(true);
    try {
      ReportDocument doc = widget.buildDocument().copyWith(
        storeSettings:
            context.read<StoreSettingsProvider>().settingsOrFallback,
      );

      // Every export path can carry a user-entered description.
      if (action != 'generate') {
        final String? description = await _promptDescription(doc.description);
        if (!mounted) return;
        if (description == null) return; // cancelled
        doc = doc.copyWith(description: description);
      }

      final String? message = switch (action) {
        'generate' => await _generate(doc),
        'print' => await _print(doc),
        'pdf' => await _savePdf(doc),
        'excel' => await _saveExcel(doc),
        'share' => await _share(doc),
        _ => null,
      };
      if (mounted && message != null && message.isNotEmpty) {
        showGlassSnackBar(context, message);
      }
    } catch (e) {
      if (mounted) {
        showGlassSnackBar(context, 'Export failed: $e', error: true);
      }
    } finally {
      bridge.setBusy(false);
    }
  }

  Future<String?> _promptDescription(String initial) {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return _ReportDescriptionDialog(initial: initial);
      },
    );
  }

  Future<String?> _print(ReportDocument doc) async {
    await ReportExportService.printReport(doc);
    return null;
  }

  Future<String?> _savePdf(ReportDocument doc) async {
    await ReportExportService.savePdf(doc);
    return 'PDF downloaded.';
  }

  Future<String?> _saveExcel(ReportDocument doc) async {
    await ReportExportService.saveExcel(doc);
    return 'Excel file downloaded.';
  }

  Future<String?> _share(ReportDocument doc) async {
    final bool shared = await ReportExportService.shareReport(doc);
    return shared
        ? null
        : 'Sharing unavailable – PDF downloaded instead.';
  }

  Future<String?> _generate(ReportDocument doc) async {
    if (!mounted) return null;

    final ReportFormResult? form = await showReportFormDialog(
      context,
      dialogTitle: 'Generate Report',
      subtitle: 'Pick the date range, then generate and save.',
      initialTitle: doc.title,
      initialType: widget.defaultType,
      initialPeriod: doc.subtitle,
      initialNotes: '',
      submitLabel: 'Generate & Save',
      openDatePickerOnOpen: true,
    );
    if (form == null || !mounted) return null;

    final ReportDocument customized = doc.copyWith(
      title: form.title,
      subtitle: form.periodLabel,
      description: form.notes,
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
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _ReportDescriptionDialog extends StatefulWidget {
  const _ReportDescriptionDialog({required this.initial});

  final String initial;

  @override
  State<_ReportDescriptionDialog> createState() =>
      _ReportDescriptionDialogState();
}

class _ReportDescriptionDialogState extends State<_ReportDescriptionDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: GlassPane(
        padding: const EdgeInsets.all(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Report Description',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppUi.ink(context),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Optional description added by user — shown on the report.',
                  style: TextStyle(color: AppUi.muted(context)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _ctrl,
                  autofocus: true,
                  maxLines: 3,
                  style: TextStyle(color: AppUi.ink(context)),
                  decoration: InputDecoration(
                    labelText: 'Description',
                    labelStyle: TextStyle(color: AppUi.muted(context)),
                    filled: true,
                    fillColor: AppUi.fill(context),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: AppUi.border(context)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: AppUi.accent,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () =>
                            Navigator.of(context).pop(_ctrl.text.trim()),
                        child: const Text('Continue'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
