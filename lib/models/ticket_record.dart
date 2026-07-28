import 'app_enums.dart';

class TicketRecord {
  const TicketRecord({
    required this.ticketId,
    required this.rideName,
    required this.visitorNumber,
    required this.kind,
    required this.date,
    required this.timeSlot,
    required this.price,
    required this.status,
  });

  final String ticketId;
  final String rideName;
  final int visitorNumber;
  final TicketKind kind;
  final DateTime date;
  final String timeSlot;
  final double price;
  final TicketStatus status;

  TicketRecord copyWith({TicketStatus? status}) {
    return TicketRecord(
      ticketId: ticketId,
      rideName: rideName,
      visitorNumber: visitorNumber,
      kind: kind,
      date: date,
      timeSlot: timeSlot,
      price: price,
      status: status ?? this.status,
    );
  }
}
