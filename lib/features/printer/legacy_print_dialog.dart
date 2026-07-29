import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/report_export_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/app_enums.dart';
import '../../models/booking_record.dart';
import '../../models/store_settings.dart';
import '../../models/ticket_record.dart';
import '../../providers/store_settings_provider.dart';

/// Print dialog for booking / park-tickets — one receipt slip per ticket
/// (each product/ride shown individually). Supports multi-ride checkouts.
class LegacyPrintDialog extends StatelessWidget {
  const LegacyPrintDialog({
    super.key,
    required this.bookings,
    this.branchName = '',
  }) : assert(bookings.length > 0);

  /// Single-booking convenience (park tickets / simple flows).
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

  String get _branchLabel =>
      branchName.trim().isEmpty ? '—' : branchName.trim();

  BookingRecord get _primary => bookings.first;

  double get _totalAmount => bookings.fold<double>(
        0,
        (double sum, BookingRecord b) => sum + b.finalAmount,
      );

  String get _refId {
    if (bookings.length == 1) return _primary.bookingId;
    return _primary.transactionId;
  }

  List<_TicketPrintItem> get _orderedTickets {
    final List<_TicketPrintItem> items = <_TicketPrintItem>[];
    for (final BookingRecord booking in bookings) {
      for (final TicketRecord ticket in booking.tickets) {
        items.add(_TicketPrintItem(ticket: ticket, bookingId: booking.bookingId));
      }
    }
    items.sort((_TicketPrintItem a, _TicketPrintItem b) {
      if (a.ticket.sequenceNo != 0 && b.ticket.sequenceNo != 0) {
        return a.ticket.sequenceNo.compareTo(b.ticket.sequenceNo);
      }
      return a.ticket.ticketId.compareTo(b.ticket.ticketId);
    });
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final StoreSettings settings =
        context.watch<StoreSettingsProvider>().settingsOrFallback;
    final List<_TicketPrintItem> tickets = _orderedTickets;
    final ReportDocument receiptDocument =
        _buildReceiptDocument(settings, tickets);
    final int rideCount = bookings.map((BookingRecord b) => b.rideName).toSet().length;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: GlassPane(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760, maxHeight: 680),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(Icons.print, color: Color(0xFF2ED47A)),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Print Tickets',
                      style:
                          TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text(
                '${settings.storeName} · $_branchLabel · $_refId · '
                '$rideCount ride${rideCount == 1 ? '' : 's'} · '
                '${tickets.length} tickets · PKR ${_totalAmount.toStringAsFixed(0)}',
              ),
              if (tickets.isNotEmpty)
                Text(
                  'Sequence ${tickets.first.ticket.ticketId} → ${tickets.last.ticket.ticketId}',
                  style: TextStyle(fontSize: 12, color: AppUi.muted(context)),
                ),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: tickets
                        .map(
                          (_TicketPrintItem item) => _TicketReceipt(
                            ticket: item.ticket,
                            bookingId: item.bookingId,
                            branchName: _branchLabel == '—' ? '' : _branchLabel,
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GlassButton(
                      label: 'Share',
                      icon: Icons.share_outlined,
                      compact: true,
                      expand: true,
                      height: 36,
                      tone: GlassButtonTone.secondary,
                      onPressed: () =>
                          _shareReceipt(context, receiptDocument),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: GlassButton(
                      label: 'Print Slips',
                      icon: Icons.print_outlined,
                      compact: true,
                      expand: true,
                      height: 36,
                      tone: GlassButtonTone.secondary,
                      onPressed: () => _printSlips(
                        context,
                        settings,
                        tickets.map((_TicketPrintItem i) => i.ticket).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: GlassButton(
                      label: 'PDF',
                      icon: Icons.picture_as_pdf_outlined,
                      compact: true,
                      expand: true,
                      height: 36,
                      tone: GlassButtonTone.secondary,
                      onPressed: () =>
                          _savePdf(context, receiptDocument),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: GlassButton(
                      label: 'Done',
                      icon: Icons.check,
                      compact: true,
                      expand: true,
                      height: 36,
                      onPressed: () => Navigator.of(context).pop(),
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

  ReportDocument _buildReceiptDocument(
    StoreSettings settings,
    List<_TicketPrintItem> tickets,
  ) {
    final List<List<String>> ticketRows = tickets
        .map(
          (_TicketPrintItem item) => <String>[
            item.ticket.ticketId,
            item.ticket.rideName,
            item.ticket.kind.label,
            formatShortDate(item.ticket.date),
            item.ticket.timeSlot,
            item.ticket.price.toStringAsFixed(0),
          ],
        )
        .toList();

    final List<List<String>> rideRows = bookings
        .map(
          (BookingRecord b) => <String>[
            b.bookingId,
            b.rideName,
            '${b.tickets.length}',
            b.finalAmount.toStringAsFixed(0),
          ],
        )
        .toList();

    return ReportDocument(
      title: 'Receipt $_refId',
      subtitle:
          '${settings.storeName} · $_branchLabel · ${formatDateTime(_primary.createdAt)}',
      storeSettings: settings,
      stats: <ReportStat>[
        ReportStat('Branch', _branchLabel),
        ReportStat('Ref', _refId),
        ReportStat('Rides', '${bookings.length}'),
        ReportStat('Tickets', '${tickets.length}'),
        ReportStat('Total', 'PKR ${_totalAmount.toStringAsFixed(0)}'),
      ],
      sections: <ReportTableSection>[
        if (bookings.length > 1)
          ReportTableSection(
            title: 'Rides',
            headers: const <String>['Booking', 'Ride', 'Tickets', 'Amount'],
            rows: rideRows,
          ),
        ReportTableSection(
          title: 'Tickets',
          headers: const <String>[
            'Ticket',
            'Item',
            'Kind',
            'Date',
            'Time',
            'Price',
          ],
          rows: ticketRows,
        ),
      ],
    );
  }

  Future<void> _shareReceipt(
    BuildContext context,
    ReportDocument document,
  ) async {
    try {
      final bool shared = await ReportExportService.shareReport(document);
      if (!context.mounted) return;
      showGlassSnackBar(
        context,
        shared ? 'Receipt shared successfully.' : 'Receipt PDF downloaded.',
      );
    } catch (error) {
      if (!context.mounted) return;
      showGlassSnackBar(context, 'Unable to share receipt: $error', error: true);
    }
  }

  Future<void> _printSlips(
    BuildContext context,
    StoreSettings settings,
    List<TicketRecord> tickets,
  ) async {
    try {
      await ReportExportService.printTicketSlips(
        settings: settings,
        orderId: _refId,
        tickets: tickets,
        branchName: _branchLabel == '—' ? '' : _branchLabel,
      );
    } catch (error) {
      if (!context.mounted) return;
      showGlassSnackBar(context, 'Unable to print: $error', error: true);
    }
  }

  Future<void> _savePdf(
    BuildContext context,
    ReportDocument document,
  ) async {
    try {
      final String path = await ReportExportService.savePdf(document);
      if (!context.mounted) return;
      showGlassSnackBar(
        context,
        path.isEmpty ? 'Receipt PDF downloaded.' : 'Receipt PDF saved.',
      );
    } catch (error) {
      if (!context.mounted) return;
      showGlassSnackBar(context, 'Unable to save PDF: $error', error: true);
    }
  }
}

class _TicketPrintItem {
  const _TicketPrintItem({required this.ticket, required this.bookingId});

  final TicketRecord ticket;
  final String bookingId;
}

class _TicketReceipt extends StatelessWidget {
  const _TicketReceipt({
    required this.ticket,
    required this.bookingId,
    required this.branchName,
  });

  final TicketRecord ticket;
  final String bookingId;
  final String branchName;

  @override
  Widget build(BuildContext context) {
    final StoreSettings settings =
        context.watch<StoreSettingsProvider>().settingsOrFallback;

    return Container(
      width: 220,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black26),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(color: Colors.black, fontSize: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            settings.hasLogo
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      settings.logoUrl,
                      width: 46,
                      height: 46,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _fallbackLogo(),
                    ),
                  )
                : _fallbackLogo(),
            const SizedBox(height: 6),
            Text(
              settings.storeName,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
            ),
            if (branchName.isNotEmpty)
              Text(
                branchName,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              ),
            Text(settings.address, textAlign: TextAlign.center),
            if (settings.phone.isNotEmpty)
              Text(settings.phone, textAlign: TextAlign.center),
            const Divider(color: Colors.black26, height: 12),
            if (branchName.isNotEmpty) _kv('Branch', branchName),
            _kv('Ticket', ticket.ticketId),
            _kv('Booking', bookingId),
            _kv('Item', ticket.rideName),
            _kv('Kind', ticket.kind.label),
            _kv('Date', formatShortDate(ticket.date)),
            _kv('Time', ticket.timeSlot),
            if (ticket.sequenceNo > 0) _kv('Seq', '${ticket.sequenceNo}'),
            const Divider(color: Colors.black26, height: 12),
            Text(
              'PKR ${ticket.price.toStringAsFixed(0)}',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              settings.email.isEmpty
                  ? 'Thank you for visiting!'
                  : settings.email,
              textAlign: TextAlign.center,
              style: const TextStyle(fontStyle: FontStyle.italic),
            ),
            Text('Please keep this receipt safe.', textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Row(
      children: <Widget>[
        Text('$k:', style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            v,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _fallbackLogo() {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: const Color(0xFFEFF7EE),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.black12),
      ),
      alignment: Alignment.center,
      child: const Icon(Icons.storefront_outlined, color: Color(0xFF2ED47A)),
    );
  }
}
