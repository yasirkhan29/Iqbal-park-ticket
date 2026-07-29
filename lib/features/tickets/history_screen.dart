import 'package:flutter/material.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/app_enums.dart';
import '../../models/booking_record.dart';
import '../../models/ticket_record.dart';
import '../reports/report_layout.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.bookings});

  final List<BookingRecord> bookings;

  @override
  Widget build(BuildContext context) {
    final double totalAmount = bookings.fold<double>(
      0,
      (double sum, BookingRecord booking) => sum + booking.finalAmount,
    );
    final int totalTickets = bookings.fold<int>(
      0,
      (int sum, BookingRecord booking) => sum + booking.tickets.length,
    );

    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Booking History',
          subtitle: 'Review bookings, ticket status and transaction amounts.',
          icon: Icons.history_outlined,
        ),
        ReportStatsRow(
          items: <ReportStatItem>[
            ReportStatItem(
              label: 'Transactions',
              value: '${bookings.length}',
              icon: Icons.receipt_long_outlined,
              accent: const Color(0xFF5CD6FF),
            ),
            ReportStatItem(
              label: 'Tickets Sold',
              value: '$totalTickets',
              icon: Icons.confirmation_number_outlined,
              accent: const Color(0xFFFFB155),
            ),
            ReportStatItem(
              label: 'Amount Received',
              value: 'PKR ${totalAmount.toStringAsFixed(0)}',
              icon: Icons.payments_outlined,
              accent: const Color(0xFF2ED47A),
            ),
          ],
        ),
        ReportCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ReportSectionTitle(
                title: 'Transaction Ledger',
                subtitle: bookings.isEmpty
                    ? 'No bookings yet'
                    : '${bookings.length} bookings in history',
              ),
              const SizedBox(height: 12),
              if (bookings.isEmpty)
                const ReportEmptyState(
                  message: 'No bookings available yet. Create a booking to begin.',
                )
              else ...<Widget>[
                const Row(
                  children: <Widget>[
                    ReportTh('Transaction', flex: 3),
                    ReportTh('Payment', flex: 2),
                    ReportTh('Tickets', flex: 2),
                    ReportTh('Amount', end: true, flex: 2),
                  ],
                ),
                Divider(height: 16, color: AppUi.border(context)),
                ...bookings.map(
                  (BookingRecord booking) => _ledgerRow(context, booking),
                ),
              ],
            ],
          ),
        ),
        if (bookings.isNotEmpty)
          ...bookings.map(
            (BookingRecord booking) => Padding(
              padding: const EdgeInsets.only(bottom: 0),
              child: _bookingDetail(context, booking),
            ),
          ),
      ],
    );
  }

  Widget _ledgerRow(BuildContext context, BookingRecord booking) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  booking.transactionId,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${booking.customerName} · ${formatDateTime(booking.createdAt)}',
                  style: TextStyle(fontSize: 12, color: AppUi.muted(context)),
                ),
              ],
            ),
          ),
          Expanded(flex: 2, child: Text(booking.paymentMethod.label)),
          Expanded(flex: 2, child: Text('${booking.tickets.length}')),
          Expanded(
            flex: 2,
            child: Text(
              'PKR ${booking.finalAmount.toStringAsFixed(0)}',
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bookingDetail(BuildContext context, BookingRecord booking) {
    return ReportCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${booking.bookingId} · ${booking.customerName}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${booking.rideName} · ${formatShortDate(booking.date)} · ${booking.timeSlot}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppUi.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: booking.paymentMethod.label,
                color: const Color(0xFF8FD3FF),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: InfoPill(
                  icon: Icons.receipt_long_outlined,
                  label: booking.transactionId,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InfoPill(
                  icon: Icons.payments_outlined,
                  label: 'PKR ${booking.finalAmount.toStringAsFixed(0)}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Tickets',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: booking.tickets.map((TicketRecord ticket) {
              return Container(
                width: 220,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppUi.fill(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppUi.border(context)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      ticket.ticketId,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${ticket.kind.label} · Visitor ${ticket.visitorNumber}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppUi.muted(context),
                      ),
                    ),
                    Text('PKR ${ticket.price.toStringAsFixed(0)}'),
                    const SizedBox(height: 8),
                    StatusPill(
                      label: ticket.status == TicketStatus.valid
                          ? 'Valid'
                          : 'Used',
                      color: ticket.status == TicketStatus.valid
                          ? const Color(0xFF2ED47A)
                          : const Color(0xFFFFB155),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
