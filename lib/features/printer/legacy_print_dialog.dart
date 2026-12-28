import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/shared_widgets.dart';
import '../../models/booking_record.dart';
import '../../models/printer_config.dart';
import '../../models/store_settings.dart';
import '../../models/ticket_record.dart';
import '../../providers/printer_provider.dart';
import '../../providers/store_settings_provider.dart';
import 'compact_pos_receipt.dart';
import 'print_recovery_dialog.dart';

/// Compact receipt for booking / park-tickets (same thermal layout as POS).
class LegacyPrintDialog extends StatefulWidget {
  const LegacyPrintDialog({
    super.key,
    required this.bookings,
    this.branchName = '',
  }) : assert(bookings.length > 0);

  factory LegacyPrintDialog.single({
    Key? key,
    required BookingRecord booking,
    String branchName = '',
  }) {
    return LegacyPrintDialog(
      key: key,
      bookings: <BookingRecord>[booking],
      branchName: branchName,
    );
  }

  final List<BookingRecord> bookings;
  final String branchName;

  @override
  State<LegacyPrintDialog> createState() => _LegacyPrintDialogState();
}

class _LegacyPrintDialogState extends State<LegacyPrintDialog> {
  int _printed = 0;
  int _total = 0;
  bool _printing = false;
  bool _printDone = false;
  String? _printError;

  String get _ticketTitle =>
      context.read<PrinterProvider>().config.receiptTitle;

  List<(BookingRecord, TicketRecord)> get _tickets {
    final List<(BookingRecord, TicketRecord)> items =
        <(BookingRecord, TicketRecord)>[];
    for (final BookingRecord booking in widget.bookings) {
      for (final TicketRecord ticket in booking.tickets) {
        items.add((booking, ticket));
      }
    }
    items.sort((a, b) {
      if (a.$2.sequenceNo != 0 && b.$2.sequenceNo != 0) {
        return a.$2.sequenceNo.compareTo(b.$2.sequenceNo);
      }
      return a.$2.ticketId.compareTo(b.$2.ticketId);
    });
    return items;
  }

  List<ThermalSlip> _buildThermalSlips() {
    final List<(BookingRecord, TicketRecord)> tickets = _tickets;
    return <ThermalSlip>[
      for (int i = 0; i < tickets.length; i++)
        ThermalSlip(
          storeName: _ticketTitle,
          createdAt: tickets[i].$1.createdAt,
          tokenNo:
              tickets[i].$2.sequenceNo > 0 ? tickets[i].$2.sequenceNo : i + 1,
          lines: <ThermalSlipLine>[
            ThermalSlipLine(
              title: tickets[i].$2.rideName,
              unitPrice: tickets[i].$2.price,
              quantity: 1,
            ),
          ],
          total: tickets[i].$2.price,
        ),
    ];
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoPrint());
  }

  bool get _isHardPrintError =>
      _printError != null &&
      _printError != 'No printer selected — preview only' &&
      _printError != 'Preview mode — not printed';

  /// [from] = slips already printed; a Resume continues there instead of
  /// re-printing the whole batch.
  Future<void> _autoPrint({int from = 0}) async {
    if (!mounted) return;
    final PrinterProvider printer = context.read<PrinterProvider>();
    final List<ThermalSlip> slips = _buildThermalSlips();
    setState(() {
      _total = slips.length;
      _printed = from;
      _printError = null;
    });

    if (printer.isPreviewMode) {
      setState(() {
        _printDone = true;
        _printed = slips.length;
        _printError = 'Preview mode — not printed';
      });
      return;
    }

    if (!printer.shouldPrint) {
      setState(() {
        _printDone = true;
        _printError = 'No printer selected — preview only';
      });
      return;
    }

    setState(() => _printing = true);
    final bool ok = await printer.printBatch(
      slips,
      from: from,
      label: 'Booking',
      onProgress: (int printed, int total) {
        if (!mounted) return;
        setState(() {
          _printed = printed;
          _total = total;
        });
      },
    );
    if (!mounted) return;
    setState(() {
      _printing = false;
      _printDone = true;
      if (!ok) {
        _printError = printer.lastError ?? 'Print failed';
      }
    });
    if (!ok && slips.length > 1) await _askRecovery();
  }

  /// Popup: resume from a token the operator confirms on paper, reprint
  /// all, or cancel the rest.
  Future<void> _askRecovery() async {
    final PrinterProvider printer = context.read<PrinterProvider>();
    final PrintRecoveryChoice? choice = await showPrintRecoveryDialog(
      context,
      slips: _buildThermalSlips(),
      printedGuess: _printed,
      reason: _printError,
      label: 'Booking',
    );
    if (!mounted || choice == null) return;
    if (choice.cancel) {
      await printer.clearPendingBatch();
      return;
    }
    setState(() {
      _printDone = false;
      _printError = null;
    });
    await _autoPrint(from: choice.from);
  }

  Future<void> _retryPrint() async {
    if (_buildThermalSlips().length > 1) {
      await _askRecovery();
      return;
    }
    setState(() {
      _printDone = false;
      _printError = null;
    });
    await _autoPrint();
  }

  @override
  Widget build(BuildContext context) {
    final StoreSettings settings =
        context.watch<StoreSettingsProvider>().settingsOrFallback;
    final PrinterProvider printer = context.watch<PrinterProvider>();
    final List<(BookingRecord, TicketRecord)> tickets = _tickets;
    final double progress =
        _total <= 0 ? 0 : (_printed / _total).clamp(0.0, 1.0);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: GlassPane(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(Icons.receipt_long, color: Color(0xFF2ED47A)),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Receipt',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text(
                '${settings.storeName} · ${tickets.length} slip(s)',
                style: TextStyle(fontSize: 12, color: AppUi.muted(context)),
              ),
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Icon(
                    printer.isPreviewMode
                        ? Icons.visibility_outlined
                        : Icons.print_outlined,
                    size: 14,
                    color: printer.shouldPrint && printer.connected
                        ? const Color(0xFF2ED47A)
                        : AppUi.muted(context),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      printer.isPreviewMode
                          ? 'Preview mode'
                          : printer.shouldPrint
                              ? printer.printerLabel
                              : 'No printer selected',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppUi.muted(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      _printing
                          ? 'Printing $_printed of $_total…'
                          : printer.isPreviewMode
                              ? 'Preview only — $_total receipt'
                                  '${_total == 1 ? '' : 's'}'
                              : _printDone &&
                                      _printError == null &&
                                      printer.shouldPrint
                                  ? 'Printed $_printed of $_total'
                                  : _printError ??
                                      (printer.shouldPrint
                                          ? 'Ready'
                                          : 'Set Printer mode + printer in Settings'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _isHardPrintError
                            ? const Color(0xFFEF4444)
                            : AppUi.muted(context),
                      ),
                    ),
                  ),
                  if (_printDone &&
                      _isHardPrintError &&
                      printer.shouldPrint &&
                      !_printing)
                    TextButton(
                      onPressed: _retryPrint,
                      child: Text(
                        _printed > 0 && _printed < _total
                            ? 'Resume…'
                            : 'Retry',
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: _printing || _printDone ? progress : 0,
                  minHeight: 8,
                  backgroundColor: AppUi.fillStrong(context),
                  color: _isHardPrintError
                      ? const Color(0xFFEF4444)
                      : const Color(0xFF2ED47A),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: <Widget>[
                      for (int i = 0; i < tickets.length; i++)
                        CompactPosReceipt(
                          storeName: _ticketTitle,
                          address: '',
                          createdAt: tickets[i].$1.createdAt,
                          tokenNo: tickets[i].$2.sequenceNo > 0
                              ? tickets[i].$2.sequenceNo
                              : i + 1,
                          lines: <CompactReceiptLine>[
                            CompactReceiptLine(
                              title: tickets[i].$2.rideName,
                              unitPrice: tickets[i].$2.price,
                              quantity: 1,
                            ),
                          ],
                          total: tickets[i].$2.price,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
