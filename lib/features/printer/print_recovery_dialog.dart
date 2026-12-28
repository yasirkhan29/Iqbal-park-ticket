import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/glass_button.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/printer_config.dart';
import '../../providers/printer_provider.dart';

/// What the operator chose after a batch stopped.
class PrintRecoveryChoice {
  const PrintRecoveryChoice.resume(this.from) : cancel = false;
  const PrintRecoveryChoice.cancel()
      : from = 0,
        cancel = true;

  /// Index in the batch to start printing from (0 = reprint all).
  final int from;
  final bool cancel;
}

/// Popup shown when printing stops mid-batch (paper out, printer off) or
/// after a restart with an unfinished batch. The operator checks the last
/// ticket on paper and picks the token to continue from.
Future<PrintRecoveryChoice?> showPrintRecoveryDialog(
  BuildContext context, {
  required List<ThermalSlip> slips,
  required int printedGuess,
  String? reason,
  String label = '',
  bool afterRestart = false,
}) {
  return showDialog<PrintRecoveryChoice>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext ctx) => _PrintRecoveryDialog(
      slips: slips,
      printedGuess: printedGuess.clamp(0, slips.length - 1),
      reason: reason,
      label: label,
      afterRestart: afterRestart,
    ),
  );
}

/// Serial shown to the operator: token number when the slip has one,
/// otherwise its position in the batch.
int _serialOf(List<ThermalSlip> slips, int index) =>
    slips[index].tokenNo ?? (index + 1);

class _PrintRecoveryDialog extends StatefulWidget {
  const _PrintRecoveryDialog({
    required this.slips,
    required this.printedGuess,
    required this.reason,
    required this.label,
    required this.afterRestart,
  });

  final List<ThermalSlip> slips;
  final int printedGuess;
  final String? reason;
  final String label;
  final bool afterRestart;

  @override
  State<_PrintRecoveryDialog> createState() => _PrintRecoveryDialogState();
}

class _PrintRecoveryDialogState extends State<_PrintRecoveryDialog> {
  late final TextEditingController _serial = TextEditingController(
    text: '${_serialOf(widget.slips, widget.printedGuess)}',
  );
  String? _error;

  int get _first => _serialOf(widget.slips, 0);
  int get _last => _serialOf(widget.slips, widget.slips.length - 1);

  @override
  void dispose() {
    _serial.dispose();
    super.dispose();
  }

  /// Batch index of the entered serial, or null when it is not in the batch.
  int? _indexOf(int serial) {
    for (int i = 0; i < widget.slips.length; i++) {
      if (_serialOf(widget.slips, i) == serial) return i;
    }
    return null;
  }

  void _resume() {
    final int? serial = int.tryParse(_serial.text.trim());
    final int? index = serial == null ? null : _indexOf(serial);
    if (index == null) {
      setState(() => _error = 'Enter a token from $_first to $_last');
      return;
    }
    Navigator.of(context).pop(PrintRecoveryChoice.resume(index));
  }

  @override
  Widget build(BuildContext context) {
    final int total = widget.slips.length;
    final int remainingFromGuess = total - widget.printedGuess;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: GlassPane(
        padding: const EdgeInsets.all(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(Icons.print_disabled_outlined,
                      color: Color(0xFFF59E0B)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.afterRestart
                          ? 'Printing did not finish'
                          : 'Printing stopped',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                widget.afterRestart
                    ? 'The software or PC was closed while printing'
                        '${widget.label.isEmpty ? '' : ' ${widget.label}'}.'
                    : (widget.reason ?? 'The printer stopped.'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                'Batch: token $_first to $_last ($total tickets). '
                'About ${widget.printedGuess} printed, '
                '$remainingFromGuess left.',
                style: TextStyle(fontSize: 12, color: AppUi.muted(context)),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _serial,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: InputDecoration(
                  labelText: 'Resume from token No.',
                  helperText:
                      'Check the LAST ticket on paper and enter the NEXT token',
                  errorText: _error,
                  filled: true,
                  fillColor: AppUi.fillStrong(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onSubmitted: (_) => _resume(),
              ),
              const SizedBox(height: 16),
              GlassButton(
                label: 'Resume',
                expand: true,
                tone: GlassButtonTone.primary,
                onPressed: _resume,
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GlassButton(
                      label: 'Cancel rest',
                      expand: true,
                      tone: GlassButtonTone.secondary,
                      onPressed: () => Navigator.of(context)
                          .pop(const PrintRecoveryChoice.cancel()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GlassButton(
                      label: 'Reprint all $total',
                      expand: true,
                      tone: GlassButtonTone.danger,
                      onPressed: () => Navigator.of(context)
                          .pop(const PrintRecoveryChoice.resume(0)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// On app start: offer to finish a batch cut by a power failure / closed
/// app. Loops while the printer keeps failing.
Future<void> offerPendingPrintRecovery(BuildContext context) async {
  final PrinterProvider printer = context.read<PrinterProvider>();
  PendingPrintBatch? pending = printer.pendingBatch;
  bool afterRestart = true;
  while (pending != null) {
    if (!context.mounted) return;
    final PrintRecoveryChoice? choice = await showPrintRecoveryDialog(
      context,
      slips: pending.slips,
      printedGuess: pending.printed,
      reason: pending.reason,
      label: pending.label,
      afterRestart: afterRestart,
    );
    if (choice == null || choice.cancel) {
      await printer.clearPendingBatch();
      return;
    }
    if (!context.mounted) return;
    final bool ok = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext ctx) => _BatchProgressDialog(
            batch: pending!,
            from: choice.from,
          ),
        ) ??
        false;
    if (ok) return;
    pending = printer.pendingBatch;
    afterRestart = false;
  }
}

class _BatchProgressDialog extends StatefulWidget {
  const _BatchProgressDialog({required this.batch, required this.from});

  final PendingPrintBatch batch;
  final int from;

  @override
  State<_BatchProgressDialog> createState() => _BatchProgressDialogState();
}

class _BatchProgressDialogState extends State<_BatchProgressDialog> {
  late int _printed = widget.from;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    final bool ok = await context.read<PrinterProvider>().printBatch(
      widget.batch.slips,
      from: widget.from,
      label: widget.batch.label,
      onProgress: (int printed, int total) {
        if (mounted) setState(() => _printed = printed);
      },
    );
    if (mounted) Navigator.of(context).pop(ok);
  }

  @override
  Widget build(BuildContext context) {
    final int total = widget.batch.total;
    return Dialog(
      backgroundColor: Colors.transparent,
      child: GlassPane(
        padding: const EdgeInsets.all(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Printing $_printed of $total…',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: total == 0 ? 0 : _printed / total,
                minHeight: 8,
                color: const Color(0xFF2ED47A),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
