import '../../models/app_enums.dart';
import '../../models/item.dart';
import '../../models/order_line.dart';
import '../../models/order_record.dart';
import '../../models/ticket_record.dart';

/// Builds an [OrderRecord] with one ticket per unit sold (item x quantity).
class OrderService {
  OrderRecord createOrder({
    required int orderSeed,
    required int ticketSeed,
    required String branchId,
    required String userId,
    required String userName,
    required PaymentMethod paymentMethod,
    required Map<String, int> quantities,
    required List<Item> catalog,
  }) {
    final DateTime now = DateTime.now();
    final List<OrderLine> lines = <OrderLine>[];
    final List<TicketRecord> tickets = <TicketRecord>[];
    int runningTicket = ticketSeed;

    for (final MapEntry<String, int> entry in quantities.entries) {
      if (entry.value <= 0) {
        continue;
      }
      final Item item = catalog.firstWhere((Item i) => i.id == entry.key);
      lines.add(
        OrderLine(
          itemId: item.id,
          itemName: item.name,
          categoryId: item.categoryId,
          unitPrice: item.price,
          quantity: entry.value,
        ),
      );
      for (int i = 0; i < entry.value; i++) {
        tickets.add(
          TicketRecord(
            ticketId: 'PP-$runningTicket',
            rideName: item.name,
            visitorNumber: tickets.length + 1,
            kind: TicketKind.adult,
            date: now,
            timeSlot: _timeSlot(now),
            price: item.price,
            status: TicketStatus.valid,
          ),
        );
        runningTicket++;
      }
    }

    final double total = lines.fold<double>(
      0,
      (double sum, OrderLine line) => sum + line.lineTotal,
    );

    return OrderRecord(
      orderId: 'OR-$orderSeed',
      branchId: branchId,
      userId: userId,
      userName: userName,
      createdAt: now,
      paymentMethod: paymentMethod,
      lines: lines,
      tickets: tickets,
      total: total,
    );
  }

  String _timeSlot(DateTime dt) {
    final int h12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final String suffix = dt.hour >= 12 ? 'PM' : 'AM';
    return '${h12.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')} $suffix';
  }
}
