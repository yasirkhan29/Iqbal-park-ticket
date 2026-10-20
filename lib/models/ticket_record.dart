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
    this.branchId = '',
    this.sequenceNo = 0,
  });

  final String ticketId;
  final String rideName;
  final int visitorNumber;
  final TicketKind kind;
  final DateTime date;
  final String timeSlot;
  final double price;
  final TicketStatus status;

  /// Branch that issued this ticket (for per-branch sequences).
  final String branchId;

  /// Daily token number for this branch (1, 2, 3…), resets at Pakistan midnight.
  final int sequenceNo;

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
      branchId: branchId,
      sequenceNo: sequenceNo,
    );
  }
}
