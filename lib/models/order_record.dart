import 'app_enums.dart';
import 'order_line.dart';
import 'ticket_record.dart';

/// A completed order (aka booking) built by the Order panel.
class OrderRecord {
  const OrderRecord({
    required this.orderId,
    required this.branchId,
    required this.userId,
    required this.userName,
    required this.createdAt,
    required this.paymentMethod,
    required this.lines,
    required this.tickets,
    required this.total,
    this.branchName = '',
  });

  final String orderId;
  final String branchId;
  final String branchName;
  final String userId;
  final String userName;
  final DateTime createdAt;
  final PaymentMethod paymentMethod;
  final List<OrderLine> lines;
  final List<TicketRecord> tickets;
  final double total;

  int get ticketCount => tickets.length;

  OrderRecord copyWith({
    PaymentMethod? paymentMethod,
    List<OrderLine>? lines,
    double? total,
    String? branchName,
  }) {
    return OrderRecord(
      orderId: orderId,
      branchId: branchId,
      branchName: branchName ?? this.branchName,
      userId: userId,
      userName: userName,
      createdAt: createdAt,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      lines: lines ?? this.lines,
      tickets: tickets,
      total: total ?? this.total,
    );
  }
}
