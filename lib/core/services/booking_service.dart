import 'dart:math' as math;

import '../../models/app_enums.dart';
import '../../models/booking_draft.dart';
import '../../models/booking_record.dart';
import '../../models/ride_info.dart';
import '../../models/ticket_record.dart';

class BookingService {
  BookingRecord createBooking({
    required BookingDraft draft,
    required RideInfo ride,
    required int bookingSeed,
    required int transactionSeed,
    required int ticketSeed,
  }) {
    final double subtotal = (draft.adultCount * ride.price) +
        (draft.childCount * ride.price * 0.7) +
        (draft.vipCount * ride.price * 1.5);
    final double tax = subtotal * 0.12;
    final double discount =
        draft.couponCode.trim().toUpperCase() == 'PARK10' ? subtotal * 0.10 : 0;
    final double finalAmount = math.max(0, subtotal + tax - discount);

    final List<TicketRecord> tickets = <TicketRecord>[];
    int runningSeed = ticketSeed;

    void addTickets(int count, TicketKind kind, double unitPrice) {
      for (int i = 0; i < count; i++) {
        final int serial = runningSeed++;
        tickets.add(
          TicketRecord(
            ticketId: 'PP-$serial',
            rideName: ride.name,
            visitorNumber: tickets.length + 1,
            kind: kind,
            date: draft.date,
            timeSlot: draft.timeSlot,
            price: unitPrice,
            status: TicketStatus.valid,
          ),
        );
      }
    }

    addTickets(draft.adultCount, TicketKind.adult, ride.price);
    addTickets(draft.childCount, TicketKind.child, ride.price * 0.7);
    addTickets(draft.vipCount, TicketKind.vip, ride.price * 1.5);

    return BookingRecord(
      bookingId: 'BK-$bookingSeed',
      transactionId: 'TX-$transactionSeed',
      customerName: draft.customerName.trim().isEmpty
          ? 'Walk-in Guest'
          : draft.customerName.trim(),
      rideName: ride.name,
      createdAt: DateTime.now(),
      date: draft.date,
      timeSlot: draft.timeSlot,
      paymentMethod: draft.paymentMethod,
      subtotal: subtotal,
      tax: tax,
      discount: discount,
      finalAmount: finalAmount,
      tickets: tickets,
    );
  }
}
