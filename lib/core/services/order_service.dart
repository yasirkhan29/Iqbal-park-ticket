import '../../models/app_enums.dart';
import '../../models/item.dart';
import '../../models/order_line.dart';
import '../../models/order_record.dart';
import '../../models/ticket_record.dart';
import '../../providers/app_controller.dart';

/// Builds an [OrderRecord] with one ticket per unit sold (item x quantity).
class OrderService {
  OrderRecord createOrder({
    required int orderSeed,
    required String branchId,
    required String branchName,
    required String userId,
    required String userName,
    required PaymentMethod paymentMethod,
    required Map<String, int> quantities,
    required List<Item> catalog,
    required List<AllocatedTicketNumber> allocatedTickets,
  }) {
    final DateTime now = DateTime.now();
    final List<OrderLine> lines = <OrderLine>[];
    final List<TicketRecord> tickets = <TicketRecord>[];
    int ticketCursor = 0;

    // Catalog order so ticket sequence follows menu order.
    final List<MapEntry<String, int>> ordered = quantities.entries
        .where((MapEntry<String, int> e) => e.value > 0)
        .toList()
      ..sort((MapEntry<String, int> a, MapEntry<String, int> b) {
        final int ia = catalog.indexWhere((Item i) => i.id == a.key);
        final int ib = catalog.indexWhere((Item i) => i.id == b.key);
        return ia.compareTo(ib);
      });

    for (final MapEntry<String, int> entry in ordered) {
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
        final AllocatedTicketNumber allocated = allocatedTickets[ticketCursor];
        ticketCursor++;
        tickets.add(
          TicketRecord(
            ticketId: allocated.ticketId,
            rideName: item.name,
            visitorNumber: tickets.length + 1,
            kind: TicketKind.adult,
            date: now,
            timeSlot: _timeSlot(now),
            price: item.price,
            status: TicketStatus.valid,
            branchId: branchId,
            sequenceNo: allocated.sequenceNo,
          ),
        );
      }
    }

    final double total = lines.fold<double>(
      0,
      (double sum, OrderLine line) => sum + line.lineTotal,
    );

    return OrderRecord(
      orderId: 'OR-$orderSeed',
      branchId: branchId,
      branchName: branchName,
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
