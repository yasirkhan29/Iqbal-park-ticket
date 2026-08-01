import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/shared_widgets.dart';
import '../../models/booking_record.dart';
import '../../models/store_settings.dart';
import '../../models/ticket_record.dart';
import '../../providers/store_settings_provider.dart';
import 'compact_pos_receipt.dart';

/// Compact receipt for booking / park-tickets (same thermal layout as POS).
class LegacyPrintDialog extends StatelessWidget {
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

  List<(BookingRecord, TicketRecord)> get _tickets {
    final List<(BookingRecord, TicketRecord)> items =
        <(BookingRecord, TicketRecord)>[];
    for (final BookingRecord booking in bookings) {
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

  @override
  Widget build(BuildContext context) {
    final StoreSettings settings =
        context.watch<StoreSettingsProvider>().settingsOrFallback;
    final List<(BookingRecord, TicketRecord)> tickets = _tickets;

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
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text(
                '${settings.storeName} · ${tickets.length} slip(s)',
                style: TextStyle(fontSize: 12, color: AppUi.muted(context)),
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
                          storeName: 'Iqbal Park Ticket',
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
