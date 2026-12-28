import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/shared_widgets.dart';
import '../../models/order_line.dart';
import '../../models/order_record.dart';
import '../../models/printer_config.dart';
import '../../models/store_settings.dart';
import '../../models/ticket_record.dart';
import '../../providers/printer_provider.dart';
import '../../providers/store_settings_provider.dart';
import 'compact_pos_receipt.dart';
import 'print_recovery_dialog.dart';

/// Compact receipt preview after Place Order.
///
/// When [oneSlipPerTicket] is true (Ticket Booking), each ticket gets its own
/// receipt — qty 1 → 1 slip, qty 3 → 3 slips, qty 4 → 4 slips.
///
/// If a thermal printer is selected in Settings, printing starts automatically
/// and a progress bar tracks how many receipts have been sent.
class PrintDialog extends StatefulWidget {
  const PrintDialog({
    super.key,
    required this.order,
    this.oneSlipPerTicket = true,
  });

  final OrderRecord order;

  /// Ticket Booking: one compact slip per ticket.
  /// Food POS: one combined order slip.
  final bool oneSlipPerTicket;

  @override
  State<PrintDialog> createState() => _PrintDialogState();
}

class _PrintDialogState extends State<PrintDialog> {
  int _printed = 0;
  int _total = 0;
  bool _printing = false;
  bool _printDone = false;
  String? _printError;

  bool get _isHardPrintError =>
      _printError != null &&
      _printError != 'No printer selected — preview only' &&
      _printError != 'Preview mode — not printed';

  String get _ticketTitle =>
      context.read<PrinterProvider>().config.receiptTitle;

  String get _regNo {
    final String id = widget.order.orderId;
    if (id.startsWith('ORD-')) return id.substring(4);
    return id;
  }

  int _tokenForTickets(List<TicketRecord> tickets, int index) {
    final int seq = tickets[index].sequenceNo;
    if (seq > 0) return seq;
    return index + 1;
  }

  int _orderToken() {
    int? smallest;
    for (final TicketRecord ticket in widget.order.tickets) {
      if (ticket.sequenceNo < 1) continue;
      if (smallest == null || ticket.sequenceNo < smallest) {
        smallest = ticket.sequenceNo;
      }
    }
    return smallest ?? 1;
  }

  List<TicketRecord> get _orderedTickets {
    return List<TicketRecord>.of(widget.order.tickets)
      ..sort((TicketRecord a, TicketRecord b) {
        if (a.sequenceNo != 0 && b.sequenceNo != 0) {
          return a.sequenceNo.compareTo(b.sequenceNo);
        }
        return a.ticketId.compareTo(b.ticketId);
      });
  }

  List<Widget> _buildPreviewSlips(StoreSettings settings, int paperWidthMm) {
    if (widget.oneSlipPerTicket && widget.order.tickets.isNotEmpty) {
      final List<TicketRecord> tickets = _orderedTickets;
      return <Widget>[
        for (int i = 0; i < tickets.length; i++)
          CompactPosReceipt(
            storeName: _ticketTitle,
            address: '',
            createdAt: widget.order.createdAt,
            tokenNo: _tokenForTickets(tickets, i),
            paperWidthMm: paperWidthMm,
            lines: <CompactReceiptLine>[
              CompactReceiptLine(
                title: tickets[i].rideName,
                unitPrice: tickets[i].price,
                quantity: 1,
              ),
            ],
            total: tickets[i].price,
          ),
      ];
    }

    return <Widget>[
      CompactPosReceipt(
        storeName: _ticketTitle,
        address: '',
        createdAt: widget.order.createdAt,
        tokenNo: _orderToken(),
        paperWidthMm: paperWidthMm,
        lines: widget.order.lines
            .map(
              (OrderLine line) => CompactReceiptLine(
                title: line.itemName,
                unitPrice: line.unitPrice,
                quantity: line.quantity,
              ),
            )
            .toList(),
        total: widget.order.total,
      ),
    ];
  }

  List<ThermalSlip> _buildThermalSlips() {
    if (widget.oneSlipPerTicket && widget.order.tickets.isNotEmpty) {
      final List<TicketRecord> tickets = _orderedTickets;
      return <ThermalSlip>[
        for (int i = 0; i < tickets.length; i++)
          ThermalSlip(
            storeName: _ticketTitle,
            createdAt: widget.order.createdAt,
            tokenNo: _tokenForTickets(tickets, i),
            lines: <ThermalSlipLine>[
              ThermalSlipLine(
                title: tickets[i].rideName,
                unitPrice: tickets[i].price,
                quantity: 1,
              ),
            ],
            total: tickets[i].price,
          ),
      ];
    }

    return <ThermalSlip>[
      ThermalSlip(
        storeName: _ticketTitle,
        createdAt: widget.order.createdAt,
        tokenNo: _orderToken(),
        lines: widget.order.lines
            .map(
              (OrderLine line) => ThermalSlipLine(
                title: line.itemName,
                unitPrice: line.unitPrice,
                quantity: line.quantity,
              ),
            )
            .toList(),
        total: widget.order.total,
      ),
    ];
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoPrint());
  }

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
      label: widget.order.orderId,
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
    final List<ThermalSlip> slips = _buildThermalSlips();
    final PrintRecoveryChoice? choice = await showPrintRecoveryDialog(
      context,
      slips: slips,
      printedGuess: _printed,
      reason: _printError,
      label: widget.order.orderId,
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
    final int paperWidthMm = printer.config.paperWidthMm;
    final List<Widget> slips = _buildPreviewSlips(settings, paperWidthMm);
    final int ticketCount = widget.order.tickets.length;
    final String summary = widget.oneSlipPerTicket && ticketCount > 0
        ? '${settings.storeName} · $_regNo · $ticketCount ticket'
            '${ticketCount == 1 ? '' : 's'} · $ticketCount receipt'
            '${ticketCount == 1 ? '' : 's'}'
        : '${settings.storeName} · $_regNo · 1 receipt';

    final Size screen = MediaQuery.sizeOf(context);
    final double dialogMaxW = screen.width - 48;
    final double dialogMaxH = screen.height - 48;
    // Ticket booking: up to 3 slips per row.
    final double slipW = paperWidthMm >= 80 ? 320 : 220;
    const double slipGap = 10;
    final double gridWidth = widget.oneSlipPerTicket
        ? (slipW * 3) + (slipGap * 2)
        : slipW;
    final double progress =
        _total <= 0 ? 0 : (_printed / _total).clamp(0.0, 1.0);

    final Widget closeRow = Row(
      children: <Widget>[
        const Icon(Icons.receipt_long, color: Color(0xFF2ED47A), size: 20),
        const SizedBox(width: 6),
        const Expanded(
          child: Text(
            'Receipt',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
        IconButton(
          tooltip: 'Close',
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close, size: 22),
        ),
      ],
    );

    final Widget meta = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          summary,
          style: TextStyle(fontSize: 11, color: AppUi.muted(context)),
        ),
        const SizedBox(height: 6),
          _PrinterChip(
            label: printer.isPreviewMode
                ? 'Preview mode'
                : printer.shouldPrint
                    ? printer.printerLabel
                    : 'No printer selected',
            connected: printer.connected && printer.shouldPrint,
          ),
          const SizedBox(height: 8),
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
                    _printed > 0 && _printed < _total ? 'Resume…' : 'Retry',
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
        const SizedBox(height: 8),
      ],
    );

    final Widget slipsGrid = widget.oneSlipPerTicket
        ? Wrap(
            spacing: slipGap,
            runSpacing: slipGap,
            children: slips,
          )
        : slips.first;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: GlassPane(
        padding: const EdgeInsets.all(10),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: gridWidth.clamp(280, dialogMaxW),
            maxHeight: dialogMaxH,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Close stays pinned at the top — never scrolls away.
              closeRow,
              meta,
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: (dialogMaxH - 160).clamp(120, dialogMaxH),
                ),
                child: SingleChildScrollView(
                  child: slipsGrid,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrinterChip extends StatelessWidget {
  const _PrinterChip({
    required this.label,
    required this.connected,
  });

  final String label;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    final Color color =
        connected ? const Color(0xFF2ED47A) : AppUi.muted(context);
    return Row(
      children: <Widget>[
        Icon(Icons.print_outlined, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
