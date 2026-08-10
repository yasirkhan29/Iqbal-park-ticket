import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/services/report_export_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/booking_record.dart';
import '../../models/closing_session.dart';
import '../../models/denomination.dart';
import '../../models/order_record.dart';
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
  final List<_OtherRowCtrls> _otherRows = <_OtherRowCtrls>[];
  late final _ShiftOrderSummary _shift;

  @override
  void initState() {
    super.initState();
    _shift = _ShiftOrderSummary.fromController(widget.controller);
    _ctrls = <int, TextEditingController>{
      for (final Denomination d in widget.controller.denominations)
        d.value: TextEditingController(
          text: '${_shift.suggestedNotes[d.value] ?? 0}',
        ),
    };
    _notesCtrl = TextEditingController();
    _otherRows.add(_OtherRowCtrls());
    // Leftover coins / odd amount from note breakdown → Other suggestion.
    if (_shift.suggestedOther > 0) {
      _otherRows.first.amount.text =
          _shift.suggestedOther.toStringAsFixed(0);
      _otherRows.first.description.text = 'From orders (odd amount)';
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in _ctrls.values) {
      c.dispose();
    }
    for (final _OtherRowCtrls row in _otherRows) {
      row.dispose();
    }
    _notesCtrl.dispose();
    super.dispose();
  }

  void _fillNotesFromOrders() {
    setState(() {
      for (final Denomination d in widget.controller.denominations) {
        _ctrls[d.value]!.text = '${_shift.suggestedNotes[d.value] ?? 0}';
      }
      if (_shift.suggestedOther > 0) {
        if (_otherRows.isEmpty) {
          _otherRows.add(_OtherRowCtrls());
        }
        _otherRows.first.amount.text =
            _shift.suggestedOther.toStringAsFixed(0);
        if (_otherRows.first.description.text.trim().isEmpty) {
          _otherRows.first.description.text = 'From orders (odd amount)';
        }
      }
    });
  }

  List<OtherAmount> _otherAmounts() {
    final List<OtherAmount> result = <OtherAmount>[];
    for (final _OtherRowCtrls row in _otherRows) {
      final double amount = double.tryParse(row.amount.text.trim()) ?? 0;
      if (amount <= 0) continue;
      result.add(
        OtherAmount(
          amount: amount,
          description: row.description.text.trim(),
        ),
      );
    }
    return result;
  }

  void _addOtherRow() {
    setState(() {
      _otherRows.add(_OtherRowCtrls());
    });
  }

  void _removeOtherRow(int index) {
    if (_otherRows.length <= 1) {
      _otherRows[0].amount.clear();
      _otherRows[0].description.clear();
      setState(() {});
      return;
    }
    setState(() {
      _otherRows.removeAt(index).dispose();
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
    for (final OtherAmount other in _otherAmounts()) {
      rows.add(
        _DenomRow(
          value: 0,
          quantity: 1,
          amount: other.amount,
          label: other.description.isEmpty
              ? 'Other'
              : 'Other (${other.description})',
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
          (OtherAmount other) => _DenomRow(
            value: 0,
            quantity: 1,
            amount: other.amount,
            label: other.description.isEmpty
                ? 'Other'
                : 'Other (${other.description})',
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
      originalBalance: session?.saleAmount ?? _shift.originalBalance,
      otherTotal: session?.otherTotal ??
          _otherAmounts().fold<double>(0, (double s, OtherAmount o) => s + o.amount),
      onlineSales: _shift.onlineSales,
      offlineSales: _shift.offlineSales,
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
    _showClosingResult(session).then((_) {
      if (!mounted) return;
      Navigator.of(context).pop(
        _CashCountResult(submitted: true, documentToPrint: doc),
      );
    });
  }

  Future<void> _showClosingResult(ClosingSession session) async {
    final double original = session.saleAmount > 0
        ? session.saleAmount
        : _shift.originalBalance;
    final double counted = session.countedTotal;
    final double variance = counted - original;
    final double otherTotal = session.otherTotal;
    final String statusLabel;
    final Color statusColor;
    if (variance == 0) {
      statusLabel = 'Cash Equal';
      statusColor = const Color(0xFF2ED47A);
    } else if (variance < 0) {
      statusLabel = 'Cash Low (Short)';
      statusColor = const Color(0xFFFF6B6B);
    } else {
      statusLabel = 'Cash Over';
      statusColor = const Color(0xFF5CD6FF);
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: alpha(Colors.black, 0.45),
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(28),
          child: GlassPane(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(Icons.fact_check_outlined, color: statusColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Closing Result',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppUi.ink(dialogContext),
                          ),
                        ),
                      ),
                      StatusPill(label: statusLabel, color: statusColor),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Original balance vs counted cash · Online / Offline sales.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppUi.muted(dialogContext),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _ResultRow(
                    label: 'Original Balance',
                    value: 'PKR ${original.toStringAsFixed(0)}',
                  ),
                  const SizedBox(height: 8),
                  _ResultRow(
                    label: 'Online Sales',
                    value: 'PKR ${_shift.onlineSales.toStringAsFixed(0)}',
                  ),
                  const SizedBox(height: 8),
                  _ResultRow(
                    label: 'Offline Sales',
                    value: 'PKR ${_shift.offlineSales.toStringAsFixed(0)}',
                  ),
                  const SizedBox(height: 8),
                  _ResultRow(
                    label: 'Other Amount',
                    value: 'PKR ${otherTotal.toStringAsFixed(0)}',
                  ),
                  const SizedBox(height: 8),
                  _ResultRow(
                    label: 'Counted Cash',
                    value: 'PKR ${counted.toStringAsFixed(0)}',
                  ),
                  const SizedBox(height: 8),
                  _ResultRow(
                    label: 'Difference',
                    value: 'PKR ${variance.toStringAsFixed(0)}',
                    valueColor: statusColor,
                  ),
                  if (session.notes.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    _ResultRow(
                      label: 'Description',
                      value: session.notes.trim(),
                    ),
                  ],
                  const SizedBox(height: 18),
                  GlassButton(
                    label: 'OK, Continue Logout',
                    icon: Icons.check,
                    expand: true,
                    onPressed: () => Navigator.of(dialogContext).pop(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _cancel() {
    Navigator.of(context).pop(
      const _CashCountResult(submitted: false),
    );
  }

  List<Widget> _buildDenomListChildren(
    List<_DenomRow> rows,
    int denomCount,
  ) {
    final List<Widget> children = <Widget>[];
    final int total = denomCount + 1 + _otherRows.length;
    for (int index = 0; index < total; index++) {
      if (index > 0) {
        children.add(Divider(height: 1, color: AppUi.border(context)));
      }
      if (index < denomCount) {
        final Denomination d = widget.controller.denominations[index];
        children.add(
          _DenomInputRow(
            denomination: d,
            controller: _ctrls[d.value]!,
            amount: rows[index].amount,
            suggestedQty: _shift.suggestedNotes[d.value] ?? 0,
            onChanged: () => setState(() {}),
          ),
        );
        continue;
      }
      if (index == denomCount) {
        children.add(_OtherSectionHeader(onAdd: _addOtherRow));
        continue;
      }
      final int otherIndex = index - denomCount - 1;
      final _OtherRowCtrls row = _otherRows[otherIndex];
      children.add(
        _OtherInputRow(
          amountController: row.amount,
          descriptionController: row.description,
          canRemove: _otherRows.length > 1 ||
              row.amount.text.isNotEmpty ||
              row.description.text.isNotEmpty,
          onChanged: () => setState(() {}),
          onRemove: () => _removeOtherRow(otherIndex),
        ),
      );
    }
    return children;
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
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: <Widget>[
                  const SizedBox(height: 8),
                  _MetaLine(label: 'Date', value: dateLabel),
                  const SizedBox(height: 4),
                  _MetaLine(label: 'Branch', value: widget.branchName),
                  const SizedBox(height: 4),
                  _MetaLine(
                    label: 'Till operator',
                    value: widget.operatorName,
                  ),
                  const SizedBox(height: 10),
                  _ShiftSummaryCard(
                    originalBalance: _shift.originalBalance,
                    onlineSales: _shift.onlineSales,
                    offlineSales: _shift.offlineSales,
                    orderCount: _shift.orderCount,
                    onFillNotes: _fillNotesFromOrders,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Important Notes / Description',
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
                      hintText:
                          'Description added by user for this closing…',
                      hintStyle: TextStyle(color: AppUi.muted(context)),
                      filled: true,
                      fillColor: AppUi.fill(context),
                      isDense: true,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide:
                            BorderSide(color: AppUi.border(context)),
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
                  const SizedBox(height: 12),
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
                  ..._buildDenomListChildren(rows, denomCount),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1.2, color: AppUi.border(context)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Counted Total',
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
            _MetaLine(
              label: 'Original',
              value: 'PKR ${_shift.originalBalance.toStringAsFixed(0)}',
            ),
            const SizedBox(height: 2),
            _MetaLine(
              label: 'Other Amt',
              value:
                  'PKR ${_otherAmounts().fold<double>(0, (double s, OtherAmount o) => s + o.amount).toStringAsFixed(0)}',
            ),
            const SizedBox(height: 4),
            Text(
              'After submit: Cash Equal / Low / Over. '
              'Online PKR ${_shift.onlineSales.toStringAsFixed(0)} · '
              'Offline PKR ${_shift.offlineSales.toStringAsFixed(0)}.',
              style: TextStyle(
                fontSize: 11,
                color: AppUi.muted(context),
              ),
            ),
            const SizedBox(height: 10),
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
  double originalBalance = 0,
  double otherTotal = 0,
  double onlineSales = 0,
  double offlineSales = 0,
}) {
  final double variance = total - originalBalance;
  final String cashStatus;
  if (variance == 0) {
    cashStatus = 'equal';
  } else if (variance < 0) {
    cashStatus = 'low / short';
  } else {
    cashStatus = 'over';
  }

  return ReportDocument(
    title: 'Till Closing Report',
    subtitle: closingId == null
        ? 'Logout closing · $operatorName'
        : 'Closing $closingId · $operatorName',
    description: notes,
    storeSettings: settings,
    stats: <ReportStat>[
      ReportStat('Date', dateLabel),
      if (branchName.isNotEmpty) ReportStat('Branch', branchName),
      ReportStat('Till operator', operatorName),
      ReportStat(
        'Original Balance',
        'PKR ${originalBalance.toStringAsFixed(0)}',
      ),
      ReportStat('Online Sales', 'PKR ${onlineSales.toStringAsFixed(0)}'),
      ReportStat('Offline Sales', 'PKR ${offlineSales.toStringAsFixed(0)}'),
      ReportStat('Counted total', 'PKR ${total.toStringAsFixed(0)}'),
      ReportStat('Other Amount', 'PKR ${otherTotal.toStringAsFixed(0)}'),
      ReportStat('Difference', 'PKR ${variance.toStringAsFixed(0)}'),
      ReportStat('Cash status', cashStatus),
      if (notes.isNotEmpty) ReportStat('Description', notes),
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

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppUi.fill(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppUi.border(context)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppUi.muted(context),
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: valueColor ?? AppUi.ink(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader();

  @override
  Widget build(BuildContext context) {
    final TextStyle style = TextStyle(
      fontWeight: FontWeight.w800,
      fontSize: 12,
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
            flex: 2,
            child: Text('From orders', textAlign: TextAlign.center, style: style),
          ),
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
    this.suggestedQty = 0,
  });

  final Denomination denomination;
  final TextEditingController controller;
  final double amount;
  final VoidCallback onChanged;
  final int suggestedQty;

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
            flex: 2,
            child: Text(
              '$suggestedQty',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: suggestedQty > 0
                    ? const Color(0xFFFFB155)
                    : AppUi.muted(context),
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
              'Other Amount + Description',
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

class _OtherRowCtrls {
  _OtherRowCtrls()
      : amount = TextEditingController(),
        description = TextEditingController();

  final TextEditingController amount;
  final TextEditingController description;

  void dispose() {
    amount.dispose();
    description.dispose();
  }
}

class _OtherInputRow extends StatelessWidget {
  const _OtherInputRow({
    required this.amountController,
    required this.descriptionController,
    required this.onChanged,
    required this.onRemove,
    required this.canRemove,
  });

  final TextEditingController amountController;
  final TextEditingController descriptionController;
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  final bool canRemove;

  @override
  Widget build(BuildContext context) {
    final double amount = double.tryParse(amountController.text) ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Column(
        children: <Widget>[
          Row(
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
                  controller: amountController,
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
          const SizedBox(height: 6),
          TextField(
            controller: descriptionController,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: AppUi.ink(context),
            ),
            onChanged: (_) => onChanged(),
            decoration: InputDecoration(
              hintText: 'Description (added by user)',
              hintStyle: TextStyle(color: AppUi.muted(context)),
              prefixIcon: Icon(
                Icons.description_outlined,
                color: AppUi.muted(context),
                size: 18,
              ),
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
        ],
      ),
    );
  }
}

/// Shift order totals + suggested note quantities from each order amount.
class _ShiftOrderSummary {
  const _ShiftOrderSummary({
    required this.originalBalance,
    required this.onlineSales,
    required this.offlineSales,
    required this.orderCount,
    required this.suggestedNotes,
    required this.suggestedOther,
  });

  final double originalBalance;
  final double onlineSales;
  final double offlineSales;
  final int orderCount;
  final Map<int, int> suggestedNotes;
  final double suggestedOther;

  factory _ShiftOrderSummary.fromController(AppController controller) {
    final DateTime now = DateTime.now();
    final DateTime start = controller.sessionOpenedAt ?? now;
    final List<Denomination> denoms = List<Denomination>.from(
      controller.denominations,
    )..sort((Denomination a, Denomination b) => b.value.compareTo(a.value));

    double online = 0;
    double offline = 0;
    int orderCount = 0;
    final Map<int, int> notes = <int, int>{
      for (final Denomination d in denoms) d.value: 0,
    };
    double leftover = 0;

    final String? uid = controller.currentUser?.id;
    void addNoteSuggestion(double amount) {
      if (amount <= 0) return;
      int remaining = amount.round();
      for (final Denomination d in denoms) {
        if (d.value <= 0) continue;
        final int qty = remaining ~/ d.value;
        if (qty <= 0) continue;
        notes[d.value] = (notes[d.value] ?? 0) + qty;
        remaining -= qty * d.value;
      }
      leftover += remaining;
    }

    for (final OrderRecord o in controller.orders) {
      if (uid != null && uid.isNotEmpty && o.userId != uid) continue;
      if (o.createdAt.isBefore(start) || o.createdAt.isAfter(now)) continue;
      orderCount++;
      if (o.isOfflineSale) {
        offline += o.total;
      } else {
        online += o.total;
      }
      // Order 100 once → note 100 qty +1; twice → +2; 150 → 100+50, etc.
      addNoteSuggestion(o.total);
    }

    for (final BookingRecord b in controller.bookings) {
      if (b.createdAt.isBefore(start) || b.createdAt.isAfter(now)) continue;
      orderCount++;
      online += b.finalAmount;
      addNoteSuggestion(b.finalAmount);
    }

    return _ShiftOrderSummary(
      originalBalance: online + offline,
      onlineSales: online,
      offlineSales: offline,
      orderCount: orderCount,
      suggestedNotes: notes,
      suggestedOther: leftover,
    );
  }
}

class _ShiftSummaryCard extends StatelessWidget {
  const _ShiftSummaryCard({
    required this.originalBalance,
    required this.onlineSales,
    required this.offlineSales,
    required this.orderCount,
    required this.onFillNotes,
  });

  final double originalBalance;
  final double onlineSales;
  final double offlineSales;
  final int orderCount;
  final VoidCallback onFillNotes;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppUi.fill(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppUi.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'This shift ($orderCount orders)',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: AppUi.ink(context),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              _chip(
                context,
                'Original Balance',
                'PKR ${originalBalance.toStringAsFixed(0)}',
                const Color(0xFF2ED47A),
              ),
              _chip(
                context,
                'Online',
                'PKR ${onlineSales.toStringAsFixed(0)}',
                const Color(0xFF5CD6FF),
              ),
              _chip(
                context,
                'Offline',
                'PKR ${offlineSales.toStringAsFixed(0)}',
                const Color(0xFFFFB155),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onFillNotes,
              icon: const Icon(Icons.note_add_outlined, size: 18),
              label: const Text('Fill notes from orders'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    String label,
    String value,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: alpha(color, 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: alpha(color, 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppUi.muted(context),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
