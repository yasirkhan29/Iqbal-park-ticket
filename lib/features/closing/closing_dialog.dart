import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/services/report_export_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/closing_session.dart';
import '../../models/denomination.dart';
import '../../models/store_settings.dart';
import '../../providers/app_controller.dart';
import '../../providers/store_settings_provider.dart';

/// Ask the operator whether they are closing the counter.
///
/// Returns true if closing was submitted, false if logout-only, null if cancelled.
Future<bool?> showLogoutFlow(
  BuildContext context,
  AppController controller,
) async {
  final _LogoutChoice? choice = await showGlassActionDialog<_LogoutChoice>(
    context: context,
    title: 'Are you closing the counter?',
    message:
        'If yes, enter the cash note counts for this till. '
        'You can also log out without closing.',
    icon: Icons.logout_rounded,
    actions: const <GlassDialogAction<_LogoutChoice>>[
      GlassDialogAction<_LogoutChoice>(
        label: 'Cancel',
        value: _LogoutChoice.cancel,
      ),
      GlassDialogAction<_LogoutChoice>(
        label: 'Just Logout',
        value: _LogoutChoice.logoutOnly,
      ),
      GlassDialogAction<_LogoutChoice>(
        label: 'Yes, Closing',
        value: _LogoutChoice.checkout,
        isPrimary: true,
        icon: Icons.savings_outlined,
      ),
    ],
  );

  if (choice == null || choice == _LogoutChoice.cancel) return null;
  if (choice == _LogoutChoice.logoutOnly) return false;

  if (!context.mounted) return false;

  final StoreSettings settings =
      context.read<StoreSettingsProvider>().settingsOrFallback;
  final String branchName = controller.currentBranch.name;
  final String operator = controller.operatorName;

  final _CashCountResult? result = await showDialog<_CashCountResult>(
    context: context,
    barrierDismissible: false,
    barrierColor: alpha(Colors.black, 0.40),
    builder: (BuildContext dialogContext) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: _CashCountDialog(
          controller: controller,
          settings: settings,
          branchName: branchName,
          operatorName: operator,
        ),
      );
    },
  );

  // Let the dialog route fully dispose before printing / logout.
  await WidgetsBinding.instance.endOfFrame;
  await Future<void>.delayed(const Duration(milliseconds: 50));

  if (result != null &&
      result.submitted &&
      result.documentToPrint != null) {
    try {
      await ReportExportService.printReport(result.documentToPrint!);
    } catch (error) {
      debugPrint('Closing print failed: $error');
    }
  }

  return result?.submitted ?? false;
}

enum _LogoutChoice { cancel, logoutOnly, checkout }

class _CashCountResult {
  const _CashCountResult({
    required this.submitted,
    this.documentToPrint,
  });

  final bool submitted;
  final ReportDocument? documentToPrint;
}

/// Owns text controllers for the cash-count UI — disposed only after unmount.
class _CashCountDialog extends StatefulWidget {
  const _CashCountDialog({
    required this.controller,
    required this.settings,
    required this.branchName,
    required this.operatorName,
  });

  final AppController controller;
  final StoreSettings settings;
  final String branchName;
  final String operatorName;

  @override
  State<_CashCountDialog> createState() => _CashCountDialogState();
}

class _CashCountDialogState extends State<_CashCountDialog> {
  late final Map<int, TextEditingController> _ctrls;
  late final TextEditingController _notesCtrl;
  final List<TextEditingController> _otherCtrls = <TextEditingController>[];

  @override
  void initState() {
    super.initState();
    _ctrls = <int, TextEditingController>{
      for (final Denomination d in widget.controller.denominations)
        d.value: TextEditingController(text: '0'),
    };
    _notesCtrl = TextEditingController();
    _otherCtrls.add(TextEditingController());
  }

  @override
  void dispose() {
    for (final TextEditingController c in _ctrls.values) {
      c.dispose();
    }
    for (final TextEditingController c in _otherCtrls) {
      c.dispose();
    }
    _notesCtrl.dispose();
    super.dispose();
  }

  List<double> _otherAmounts() {
    return _otherCtrls
        .map((TextEditingController c) => double.tryParse(c.text) ?? 0)
        .where((double v) => v > 0)
        .toList();
  }

  void _addOtherRow() {
    setState(() {
      _otherCtrls.add(TextEditingController());
    });
  }

  void _removeOtherRow(int index) {
    if (_otherCtrls.length <= 1) {
      _otherCtrls[0].clear();
      setState(() {});
      return;
    }
    setState(() {
      _otherCtrls.removeAt(index).dispose();
    });
  }

  List<_DenomRow> _buildRows() {
    final List<_DenomRow> rows = <_DenomRow>[];
    for (final Denomination d in widget.controller.denominations) {
      final int qty = int.tryParse(_ctrls[d.value]!.text) ?? 0;
      rows.add(
        _DenomRow(
          value: d.value,
          quantity: qty,
          amount: (d.value * qty).toDouble(),
        ),
      );
    }
    for (final double amount in _otherAmounts()) {
      rows.add(
        _DenomRow(
          value: 0,
          quantity: 1,
          amount: amount,
          label: 'Other',
        ),
      );
    }
    return rows;
  }

  double _totalOf(List<_DenomRow> rows) => rows.fold<double>(
        0,
        (double sum, _DenomRow r) => sum + r.amount,
      );

  ReportDocument _buildDoc({
    required List<_DenomRow> rows,
    required double total,
    ClosingSession? session,
  }) {
    final List<_DenomRow> printRows;
    if (session == null) {
      printRows = rows;
    } else {
      printRows = <_DenomRow>[
        ...session.counts.map(
          (DenominationCount c) => _DenomRow(
            value: c.value,
            quantity: c.count,
            amount: c.total,
          ),
        ),
        ...session.otherAmounts.map(
          (double amount) => _DenomRow(
            value: 0,
            quantity: 1,
            amount: amount,
            label: 'Other',
          ),
        ),
      ];
    }
    return _buildClosingDocument(
      settings: widget.settings,
      operatorName: session?.userName ?? widget.operatorName,
      dateLabel: session != null
          ? formatDateTime(session.closedAt)
          : formatDateTime(DateTime.now()),
      closingId: session?.id,
      notes: _notesCtrl.text.trim().isEmpty
          ? (session?.notes ?? '')
          : _notesCtrl.text.trim(),
      rows: printRows,
      total: session?.countedTotal ?? total,
      branchName: widget.branchName,
    );
  }

  Future<void> _previewPrint() async {
    final List<_DenomRow> rows = _buildRows();
    try {
      await ReportExportService.printReport(
        _buildDoc(rows: rows, total: _totalOf(rows)),
      );
    } catch (error) {
      if (!mounted) return;
      showGlassSnackBar(context, 'Print failed: $error', error: true);
    }
  }

  void _submit({required bool printAfter}) {
    final List<DenominationCount> counts = widget.controller.denominations
        .map((Denomination d) {
      final int c = int.tryParse(_ctrls[d.value]!.text) ?? 0;
      return DenominationCount(value: d.value, count: c);
    }).toList();

    // notify: false — do not rebuild AppShell under this dialog.
    final ClosingSession session = widget.controller.recordClosing(
      counts: counts,
      otherAmounts: _otherAmounts(),
      notes: _notesCtrl.text.trim(),
      notify: false,
    );

    final List<_DenomRow> rows = _buildRows();
    final ReportDocument? doc = printAfter
        ? _buildDoc(rows: rows, total: _totalOf(rows), session: session)
        : null;

    if (!mounted) return;
    Navigator.of(context).pop(
      _CashCountResult(submitted: true, documentToPrint: doc),
    );
  }

  void _cancel() {
    Navigator.of(context).pop(
      const _CashCountResult(submitted: false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<_DenomRow> rows = _buildRows();
    final double countedTotal = _totalOf(rows);
    final String dateLabel = formatDateTime(DateTime.now());
    final int denomCount = widget.controller.denominations.length;

    return GlassPane(
      padding: const EdgeInsets.all(18),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.point_of_sale_outlined,
                  color: AppUi.accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Logout / Closing',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppUi.ink(context),
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close, color: AppUi.ink(context)),
                  onPressed: _cancel,
                ),
              ],
            ),
            const SizedBox(height: 10),
            _MetaLine(label: 'Date', value: dateLabel),
            const SizedBox(height: 4),
            _MetaLine(label: 'Branch', value: widget.branchName),
            const SizedBox(height: 4),
            _MetaLine(label: 'Till operator', value: widget.operatorName),
            const SizedBox(height: 12),
            Text(
              'Important Notes',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppUi.ink(context),
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _notesCtrl,
              style: TextStyle(color: AppUi.ink(context)),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Optional notes for this closing…',
                hintStyle: TextStyle(color: AppUi.muted(context)),
                filled: true,
                fillColor: AppUi.fill(context),
                isDense: true,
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
              maxLines: 2,
            ),
            const SizedBox(height: 14),
            Text(
              'Summary of till counter Cash',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: AppUi.ink(context),
              ),
            ),
            const SizedBox(height: 8),
            const _TableHeader(),
            const SizedBox(height: 4),
            Expanded(
              child: ListView.separated(
                itemCount: denomCount + 1 + _otherCtrls.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  color: AppUi.border(context),
                ),
                itemBuilder: (BuildContext context, int index) {
                  if (index < denomCount) {
                    final Denomination d =
                        widget.controller.denominations[index];
                    return _DenomInputRow(
                      denomination: d,
                      controller: _ctrls[d.value]!,
                      amount: rows[index].amount,
                      onChanged: () => setState(() {}),
                    );
                  }
                  if (index == denomCount) {
                    return _OtherSectionHeader(onAdd: _addOtherRow);
                  }
                  final int otherIndex = index - denomCount - 1;
                  return _OtherInputRow(
                    controller: _otherCtrls[otherIndex],
                    canRemove: _otherCtrls.length > 1 ||
                        (_otherCtrls[otherIndex].text.isNotEmpty),
                    onChanged: () => setState(() {}),
                    onRemove: () => _removeOtherRow(otherIndex),
                  );
                },
              ),
            ),
            Divider(height: 1, thickness: 1.2, color: AppUi.border(context)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Total',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: AppUi.ink(context),
                      ),
                    ),
                  ),
                  Text(
                    countedTotal.toStringAsFixed(0),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      color: AppUi.accent,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              'System expected cash is not shown here. '
              'Admin Closing Report compares counted vs system sales.',
              style: TextStyle(
                fontSize: 11,
                color: AppUi.muted(context),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: GlassButton(
                    label: 'Cancel',
                    tone: GlassButtonTone.secondary,
                    compact: true,
                    expand: true,
                    height: 36,
                    onPressed: _cancel,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: GlassButton(
                    label: 'Print',
                    icon: Icons.print_outlined,
                    tone: GlassButtonTone.secondary,
                    compact: true,
                    expand: true,
                    height: 36,
                    onPressed: _previewPrint,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: GlassButton(
                    label: 'Submit & Print',
                    icon: Icons.print,
                    compact: true,
                    expand: true,
                    height: 36,
                    onPressed: () => _submit(printAfter: true),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: GlassButton(
                    label: 'Submit Closing',
                    icon: Icons.check,
                    compact: true,
                    expand: true,
                    height: 36,
                    onPressed: () => _submit(printAfter: false),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DenomRow {
  const _DenomRow({
    required this.value,
    required this.quantity,
    required this.amount,
    this.label,
  });

  final int value;
  final int quantity;
  final double amount;
  final String? label;

  String get displayLabel => label ?? value.toString();
}

ReportDocument _buildClosingDocument({
  required StoreSettings settings,
  required String operatorName,
  required String dateLabel,
  required List<_DenomRow> rows,
  required double total,
  String? closingId,
  String notes = '',
  String branchName = '',
}) {
  return ReportDocument(
    title: 'Till Closing Report',
    subtitle: closingId == null
        ? 'Logout closing · $operatorName'
        : 'Closing $closingId · $operatorName',
    storeSettings: settings,
    stats: <ReportStat>[
      ReportStat('Date', dateLabel),
      if (branchName.isNotEmpty) ReportStat('Branch', branchName),
      ReportStat('Till operator', operatorName),
      ReportStat('Counted total', 'PKR ${total.toStringAsFixed(0)}'),
      if (notes.isNotEmpty) ReportStat('Notes', notes),
    ],
    sections: <ReportTableSection>[
      ReportTableSection(
        title: 'Summary of till counter Cash',
        headers: const <String>['PKR', 'Quantity', 'Amount'],
        rows: <List<String>>[
          ...rows.map(
            (_DenomRow r) => <String>[
              r.displayLabel,
              r.label != null ? '' : r.quantity.toString(),
              r.amount.toStringAsFixed(0),
            ],
          ),
          <String>['Total', '', total.toStringAsFixed(0)],
        ],
      ),
    ],
  );
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 110,
          child: Text(
            '$label:',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: AppUi.muted(context),
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppUi.ink(context),
            ),
          ),
        ),
      ],
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader();

  @override
  Widget build(BuildContext context) {
    final TextStyle style = TextStyle(
      fontWeight: FontWeight.w800,
      fontSize: 13,
      color: AppUi.ink(context),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: AppUi.fill(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppUi.border(context)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(flex: 2, child: Text('PKR', style: style)),
          Expanded(
            flex: 3,
            child: Text('Quantity', textAlign: TextAlign.center, style: style),
          ),
          Expanded(
            flex: 2,
            child: Text('Amount', textAlign: TextAlign.right, style: style),
          ),
        ],
      ),
    );
  }
}

class _DenomInputRow extends StatelessWidget {
  const _DenomInputRow({
    required this.denomination,
    required this.controller,
    required this.amount,
    required this.onChanged,
  });

  final Denomination denomination;
  final TextEditingController controller;
  final double amount;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 2,
            child: Text(
              denomination.label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppUi.ink(context),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Row(
              children: <Widget>[
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.remove_circle_outline,
                    color: AppUi.ink(context),
                    size: 20,
                  ),
                  onPressed: () {
                    final int v = (int.tryParse(controller.text) ?? 0) - 1;
                    controller.text = (v < 0 ? 0 : v).toString();
                    onChanged();
                  },
                ),
                Expanded(
                  child: TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppUi.ink(context),
                    ),
                    onChanged: (_) => onChanged(),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: AppUi.fill(context),
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 6,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: AppUi.border(context)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(
                          color: AppUi.accent,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.add_circle_outline,
                    color: AppUi.ink(context),
                    size: 20,
                  ),
                  onPressed: () {
                    final int v = (int.tryParse(controller.text) ?? 0) + 1;
                    controller.text = v.toString();
                    onChanged();
                  },
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              amount.toStringAsFixed(0),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppUi.ink(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OtherSectionHeader extends StatelessWidget {
  const _OtherSectionHeader({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              'Other',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AppUi.ink(context),
              ),
            ),
          ),
          TextButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add, size: 18, color: AppUi.accent),
            label: const Text(
              'Add',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppUi.accent,
              ),
            ),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
          ),
        ],
      ),
    );
  }
}

class _OtherInputRow extends StatelessWidget {
  const _OtherInputRow({
    required this.controller,
    required this.onChanged,
    required this.onRemove,
    required this.canRemove,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  final bool canRemove;

  @override
  Widget build(BuildContext context) {
    final double amount = double.tryParse(controller.text) ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 2,
            child: Text(
              'Other',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppUi.muted(context),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppUi.ink(context),
              ),
              onChanged: (_) => onChanged(),
              decoration: InputDecoration(
                hintText: 'Amount',
                hintStyle: TextStyle(color: AppUi.muted(context)),
                isDense: true,
                filled: true,
                fillColor: AppUi.fill(context),
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 6,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: AppUi.border(context)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(
                    color: AppUi.accent,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                Flexible(
                  child: Text(
                    amount.toStringAsFixed(0),
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppUi.ink(context),
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Remove',
                  icon: Icon(
                    Icons.remove_circle_outline,
                    color: canRemove
                        ? const Color(0xFFFF6B6B)
                        : AppUi.muted(context),
                    size: 20,
                  ),
                  onPressed: canRemove ? onRemove : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
