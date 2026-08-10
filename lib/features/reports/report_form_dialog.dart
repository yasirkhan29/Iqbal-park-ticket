import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/report_entry.dart';
import '../../providers/app_controller.dart';

/// Result returned when the user submits the report form.
class ReportFormResult {
  const ReportFormResult({
    required this.title,
    required this.type,
    required this.periodLabel,
    required this.notes,
    this.from,
    this.to,
  });

  final String title;
  final String type;
  final String periodLabel;
  final String notes;
  final DateTime? from;
  final DateTime? to;
}

const List<String> kReportTypes = <String>[
  'Daily',
  'Weekly',
  'Monthly',
  'Order',
  'Summary',
  'Closing',
  'Trial Balance',
  'Profit & Loss',
  'Operations',
];

String _periodLabel(DateTime from, DateTime to) {
  final String a = formatShortDate(from);
  final String b = formatShortDate(to);
  if (a == b) return a;
  // ASCII hyphen — PDF fonts often lack → / – glyphs.
  return '$a - $b';
}

/// Shared create / edit form used by Generate Report and Saved Reports.
Future<ReportFormResult?> showReportFormDialog(
  BuildContext context, {
  String dialogTitle = 'Generate Report',
  String? subtitle,
  String initialTitle = '',
  String initialType = 'Daily',
  String initialPeriod = '',
  String initialNotes = '',
  String submitLabel = 'Generate & Save',
  bool openDatePickerOnOpen = false,
  DateTime? initialFrom,
  DateTime? initialTo,
}) {
  return showDialog<ReportFormResult>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext dialogCtx) {
      return _ReportFormDialog(
        dialogTitle: dialogTitle,
        subtitle: subtitle,
        initialTitle: initialTitle,
        initialType: initialType,
        initialPeriod: initialPeriod,
        initialNotes: initialNotes,
        submitLabel: submitLabel,
        openDatePickerOnOpen: openDatePickerOnOpen,
        initialFrom: initialFrom,
        initialTo: initialTo,
      );
    },
  );
}

class _ReportFormDialog extends StatefulWidget {
  const _ReportFormDialog({
    required this.dialogTitle,
    required this.subtitle,
    required this.initialTitle,
    required this.initialType,
    required this.initialPeriod,
    required this.initialNotes,
    required this.submitLabel,
    required this.openDatePickerOnOpen,
    this.initialFrom,
    this.initialTo,
  });

  final String dialogTitle;
  final String? subtitle;
  final String initialTitle;
  final String initialType;
  final String initialPeriod;
  final String initialNotes;
  final String submitLabel;
  final bool openDatePickerOnOpen;
  final DateTime? initialFrom;
  final DateTime? initialTo;

  @override
  State<_ReportFormDialog> createState() => _ReportFormDialogState();
}

class _ReportFormDialogState extends State<_ReportFormDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  late String _type;
  late DateTime _from;
  late DateTime _to;
  bool _autoPickChain = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle);
    _notesController = TextEditingController(text: widget.initialNotes);
    _type = kReportTypes.contains(widget.initialType)
        ? widget.initialType
        : 'Daily';
    final DateTime now = DateTime.now();
    _from = widget.initialFrom ??
        DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 7));
    _to = widget.initialTo ?? DateTime(now.year, now.month, now.day);

    if (widget.openDatePickerOnOpen) {
      _autoPickChain = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pickDate(isFrom: true);
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final DateTime initial = isFrom ? _from : _to;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      helpText: isFrom ? 'Select start date' : 'Select end date',
    );
    if (picked == null || !mounted) {
      _autoPickChain = false;
      return;
    }
    setState(() {
      if (isFrom) {
        _from = picked;
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = picked;
        if (_from.isAfter(_to)) _from = _to;
      }
    });
    // On Generate/Add: after From, open To once.
    if (isFrom && _autoPickChain) {
      _autoPickChain = false;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (mounted) await _pickDate(isFrom: false);
    }
  }

  void _submit() {
    if (_titleController.text.trim().isEmpty) {
      showGlassSnackBar(
        context,
        'Please fill Report Title.',
        error: true,
      );
      return;
    }
    Navigator.of(context).pop(
      ReportFormResult(
        title: _titleController.text.trim(),
        type: _type,
        periodLabel: _periodLabel(_from, _to),
        notes: _notesController.text.trim(),
        from: _from,
        to: _to,
      ),
    );
  }

  Widget _dateTile({
    required String label,
    required DateTime value,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            filled: true,
            fillColor: AppUi.fill(context),
            prefixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: AppUi.border(context)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(color: Color(0xFF2ED47A)),
            ),
          ),
          child: Text(
            formatShortDate(value),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppUi.ink(context),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: GlassPane(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  widget.dialogTitle,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (widget.subtitle != null &&
                    widget.subtitle!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    widget.subtitle!,
                    style: TextStyle(color: AppUi.muted(context)),
                  ),
                ],
                const SizedBox(height: 18),
                GlassTextField(
                  controller: _titleController,
                  label: 'Report Title *',
                  icon: Icons.description_outlined,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _type,
                  decoration: InputDecoration(
                    labelText: 'Report Type *',
                    filled: true,
                    fillColor: AppUi.fill(context),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(color: AppUi.border(context)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: Color(0xFF2ED47A)),
                    ),
                  ),
                  dropdownColor: const Color(0xFF29505A),
                  items: kReportTypes
                      .map(
                        (String item) => DropdownMenuItem<String>(
                          value: item,
                          child: Text(item),
                        ),
                      )
                      .toList(),
                  onChanged: (String? value) {
                    if (value != null) {
                      setState(() => _type = value);
                    }
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  'Period / Date Range *',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppUi.muted(context),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    _dateTile(
                      label: 'From',
                      value: _from,
                      onTap: () => _pickDate(isFrom: true),
                    ),
                    const SizedBox(width: 12),
                    _dateTile(
                      label: 'To',
                      value: _to,
                      onTap: () => _pickDate(isFrom: false),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _periodLabel(_from, _to),
                  style: TextStyle(
                    fontSize: 12,
                    color: AppUi.muted(context),
                  ),
                ),
                const SizedBox(height: 12),
                GlassTextField(
                  controller: _notesController,
                  label: 'Description (added by user)',
                  icon: Icons.description_outlined,
                ),
                const SizedBox(height: 20),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: GlassButton(
                        label: 'Cancel',
                        expand: true,
                        tone: GlassButtonTone.secondary,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GlassButton(
                        label: widget.submitLabel,
                        expand: true,
                        onPressed: _submit,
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

/// Opens the form to create a new saved report (no PDF preview).
Future<void> showCreateReportForm(
  BuildContext context,
  AppController controller, {
  String initialTitle = '',
  String initialType = 'Daily',
  String initialPeriod = '',
  String initialNotes = '',
  double? totalAmount,
  int? totalTickets,
}) async {
  final ReportFormResult? result = await showReportFormDialog(
    context,
    dialogTitle: 'Add Report',
    subtitle: 'Fill in the details to save this report.',
    initialTitle: initialTitle,
    initialType: initialType,
    initialPeriod: initialPeriod,
    initialNotes: initialNotes,
    submitLabel: 'Save Report',
    openDatePickerOnOpen: true,
  );
  if (result == null) return;
  controller.addReport(
    title: result.title,
    type: result.type,
    periodLabel: result.periodLabel,
    notes: result.notes,
    totalAmount: totalAmount,
    totalTickets: totalTickets,
  );
  if (context.mounted) {
    showGlassSnackBar(context, 'Report "${result.title}" saved.');
  }
}

/// Opens the form to edit an existing saved report.
Future<void> showEditReportForm(
  BuildContext context,
  AppController controller,
  ReportEntry report,
) async {
  final ReportFormResult? result = await showReportFormDialog(
    context,
    dialogTitle: 'Edit Report',
    subtitle: 'Update details for ${report.id}.',
    initialTitle: report.title,
    initialType: report.type,
    initialPeriod: report.periodLabel,
    initialNotes: report.notes,
    submitLabel: 'Save Changes',
  );
  if (result == null) return;
  controller.updateReport(
    reportId: report.id,
    title: result.title,
    type: result.type,
    periodLabel: result.periodLabel,
    notes: result.notes,
  );
  if (context.mounted) {
    showGlassSnackBar(context, 'Report "${result.title}" updated.');
  }
}
