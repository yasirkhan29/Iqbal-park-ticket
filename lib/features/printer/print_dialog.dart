import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/shared_widgets.dart';
import '../../models/order_line.dart';
import '../../models/order_record.dart';
import '../../models/store_settings.dart';
import '../../models/ticket_record.dart';
import '../../providers/store_settings_provider.dart';
import 'compact_pos_receipt.dart';

/// Compact receipt preview after Place Order.
///
/// When [oneSlipPerTicket] is true (Ticket Booking), each ticket gets its own
/// receipt — qty 1 → 1 slip, qty 3 → 3 slips, qty 4 → 4 slips.
class PrintDialog extends StatelessWidget {
  const PrintDialog({
    super.key,
    required this.order,
    this.oneSlipPerTicket = true,
  });

  final OrderRecord order;

  /// Ticket Booking: one compact slip per ticket.
  /// Food POS: one combined order slip.
  final bool oneSlipPerTicket;

  String get _regNo {
    final String id = order.orderId;
    if (id.startsWith('ORD-')) return id.substring(4);
    return id;
  }

  List<TicketRecord> get _orderedTickets {
    return List<TicketRecord>.of(order.tickets)
      ..sort((TicketRecord a, TicketRecord b) {
        if (a.sequenceNo != 0 && b.sequenceNo != 0) {
          return a.sequenceNo.compareTo(b.sequenceNo);
        }
        return a.ticketId.compareTo(b.ticketId);
      });
  }

  List<Widget> _buildSlips(StoreSettings settings) {
    if (oneSlipPerTicket && order.tickets.isNotEmpty) {
      final List<TicketRecord> tickets = _orderedTickets;
      return <Widget>[
        for (int i = 0; i < tickets.length; i++)
          CompactPosReceipt(
            storeName: 'Iqbal Park Ticket',
            address: '',
            createdAt: order.createdAt,
            tokenNo: tickets[i].sequenceNo > 0
                ? tickets[i].sequenceNo
                : i + 1,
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

    // Food POS / fallback: one receipt for the whole order.
    return <Widget>[
      CompactPosReceipt(
        storeName: 'Iqbal Park Ticket',
        address: '',
        createdAt: order.createdAt,
        tokenNo: 1,
        lines: order.lines
            .map(
              (OrderLine line) => CompactReceiptLine(
                title: line.itemName,
                unitPrice: line.unitPrice,
                quantity: line.quantity,
              ),
            )
            .toList(),
        total: order.total,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final StoreSettings settings =
        context.watch<StoreSettingsProvider>().settingsOrFallback;
    final List<Widget> slips = _buildSlips(settings);
    final int ticketCount = order.tickets.length;
    final String summary = oneSlipPerTicket && ticketCount > 0
        ? '${settings.storeName} · $_regNo · $ticketCount ticket'
            '${ticketCount == 1 ? '' : 's'} · $ticketCount receipt'
            '${ticketCount == 1 ? '' : 's'}'
        : '${settings.storeName} · $_regNo · 1 receipt';

    final bool multiTicketRow = oneSlipPerTicket && slips.length > 1;
    final double contentWidth =
        multiTicketRow ? slips.length * 270.0 - 10 : 260.0;
    final double screenMaxW = MediaQuery.sizeOf(context).width - 48;

    final Widget header = SizedBox(
      width: contentWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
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
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close, size: 20),
              ),
            ],
          ),
          Text(
            summary,
            style: TextStyle(fontSize: 11, color: AppUi.muted(context)),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );

    final Widget slipsRow = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < slips.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 10),
          slips[i],
        ],
      ],
    );

    final Widget body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        header,
        slipsRow,
      ],
    );

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: GlassPane(
        padding: const EdgeInsets.all(10),
        child: contentWidth > screenMaxW
            ? ConstrainedBox(
                constraints: BoxConstraints(maxWidth: screenMaxW),
                child: Align(
                  alignment: Alignment.centerLeft,
                  heightFactor: 1,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: body,
                  ),
                ),
              )
            : body,
      ),
    );
  }
}
