import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../models/app_enums.dart';
import '../../models/booking_record.dart';
import '../../models/verification_result.dart';

class VerificationService {
  VerificationOutcome verify({
    required List<BookingRecord> bookings,
    required String ticketId,
  }) {
    final String normalized = ticketId.trim().toUpperCase();
    if (normalized.isEmpty) {
      return const VerificationOutcome(
        result: VerificationResult(
          title: 'Enter ticket ID',
          message:
              'Please type a ticket number or choose one from recent tickets.',
          color: Color(0xFFFFB155),
        ),
      );
    }

    for (int bookingIndex = 0; bookingIndex < bookings.length; bookingIndex++) {
      final BookingRecord booking = bookings[bookingIndex];
      final int ticketIndex = booking.tickets.indexWhere(
        (ticket) => ticket.ticketId.toUpperCase() == normalized,
      );
      if (ticketIndex == -1) {
        continue;
      }

      final ticket = booking.tickets[ticketIndex];
      if (ticket.status == TicketStatus.used) {
        return VerificationOutcome(
          result: VerificationResult(
            title: 'Already Used',
            message:
                '${ticket.ticketId} already used on ${formatDateTime(booking.createdAt)}.',
            color: const Color(0xFFFF6B6B),
            ticket: ticket,
          ),
        );
      }

      if (DateUtils.dateOnly(ticket.date)
          .isBefore(DateUtils.dateOnly(DateTime.now()))) {
        return VerificationOutcome(
          result: VerificationResult(
            title: 'Expired',
            message:
                '${ticket.ticketId} was for ${formatShortDate(ticket.date)}.',
            color: const Color(0xFFFFB155),
            ticket: ticket,
          ),
        );
      }

      final updatedTickets = List.of(booking.tickets);
      updatedTickets[ticketIndex] = ticket.copyWith(status: TicketStatus.used);

      return VerificationOutcome(
        bookingIndex: bookingIndex,
        updatedBooking: booking.copyWith(tickets: updatedTickets),
        result: VerificationResult(
          title: 'Valid',
          message:
              '${ticket.ticketId} verified for ${ticket.rideName}. Entry granted.',
          color: const Color(0xFF2ED47A),
          ticket: updatedTickets[ticketIndex],
        ),
      );
    }

    return const VerificationOutcome(
      result: VerificationResult(
        title: 'Not Found',
        message: 'This ticket does not exist in current booking history.',
        color: Color(0xFFFF6B6B),
      ),
    );
  }
}

class VerificationOutcome {
  const VerificationOutcome({
    required this.result,
    this.bookingIndex,
    this.updatedBooking,
  });

  final VerificationResult result;
  final int? bookingIndex;
  final BookingRecord? updatedBooking;
}
