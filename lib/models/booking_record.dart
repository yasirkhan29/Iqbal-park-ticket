import 'app_enums.dart';
import 'ticket_record.dart';

class BookingRecord {
  const BookingRecord({
    required this.bookingId,
    required this.transactionId,
    required this.customerName,
    required this.rideName,
    required this.createdAt,
    required this.date,
    required this.timeSlot,
    required this.paymentMethod,
    required this.subtotal,
    required this.tax,
    required this.discount,
    required this.finalAmount,
    required this.tickets,
  });

  final String bookingId;
  final String transactionId;
  final String customerName;
  final String rideName;
  final DateTime createdAt;
  final DateTime date;
  final String timeSlot;
  final PaymentMethod paymentMethod;
  final double subtotal;
  final double tax;
  final double discount;
  final double finalAmount;
  final List<TicketRecord> tickets;

  BookingRecord copyWith({List<TicketRecord>? tickets}) {
    return BookingRecord(
      bookingId: bookingId,
      transactionId: transactionId,
      customerName: customerName,
      rideName: rideName,
      createdAt: createdAt,
      date: date,
      timeSlot: timeSlot,
      paymentMethod: paymentMethod,
      subtotal: subtotal,
      tax: tax,
      discount: discount,
      finalAmount: finalAmount,
      tickets: tickets ?? this.tickets,
    );
  }
}
