import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/app_enums.dart';
import '../../models/order_line.dart';
import '../../models/order_record.dart';
import '../../models/ticket_record.dart';

class OrderPersistenceService {
  static const String _storageKey = 'persisted_orders_v1';

  Future<List<OrderRecord>> loadOrders() async {
    try {
      final SharedPreferences preferences = await SharedPreferences.getInstance();
      final String? raw = preferences.getString(_storageKey);
      if (raw == null || raw.trim().isEmpty) {
        return const <OrderRecord>[];
      }

      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((Map item) => _orderFromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (_) {
      return const <OrderRecord>[];
    }
  }

  Future<void> saveOrders(List<OrderRecord> orders) async {
    try {
      final SharedPreferences preferences = await SharedPreferences.getInstance();
      final String encoded = jsonEncode(
        orders.map(_orderToJson).toList(),
      );
      await preferences.setString(_storageKey, encoded);
    } catch (_) {}
  }

  OrderRecord _orderFromJson(Map<String, dynamic> json) {
    return OrderRecord(
      orderId: (json['orderId'] ?? '').toString(),
      branchId: (json['branchId'] ?? '').toString(),
      userId: (json['userId'] ?? '').toString(),
      userName: (json['userName'] ?? '').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      paymentMethod: PaymentMethod.values.firstWhere(
        (PaymentMethod method) =>
            method.name == (json['paymentMethod'] ?? '').toString(),
        orElse: () => PaymentMethod.cash,
      ),
      lines: ((json['lines'] as List<dynamic>?) ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (Map line) => OrderLine(
              itemId: (line['itemId'] ?? '').toString(),
              itemName: (line['itemName'] ?? '').toString(),
              categoryId: (line['categoryId'] ?? '').toString(),
              unitPrice:
                  double.tryParse((line['unitPrice'] ?? '0').toString()) ?? 0,
              quantity: int.tryParse((line['quantity'] ?? '0').toString()) ?? 0,
            ),
          )
          .toList(),
      tickets: ((json['tickets'] as List<dynamic>?) ?? const <dynamic>[])
          .whereType<Map>()
          .map((Map ticket) => _ticketFromJson(Map<String, dynamic>.from(ticket)))
          .toList(),
      total: double.tryParse((json['total'] ?? '0').toString()) ?? 0,
      source: OrderSourceX.fromName(json['source']?.toString()),
      refOrderId: () {
        final String raw = (json['refOrderId'] ?? '').toString().trim();
        return raw.isEmpty ? null : raw;
      }(),
    );
  }

  Map<String, dynamic> _orderToJson(OrderRecord order) {
    return <String, dynamic>{
      'orderId': order.orderId,
      'branchId': order.branchId,
      'userId': order.userId,
      'userName': order.userName,
      'createdAt': order.createdAt.toIso8601String(),
      'paymentMethod': order.paymentMethod.name,
      'total': order.total,
      'source': order.source.name,
      if (order.refOrderId != null && order.refOrderId!.isNotEmpty)
        'refOrderId': order.refOrderId,
      'lines': order.lines
          .map(
            (OrderLine line) => <String, dynamic>{
              'itemId': line.itemId,
              'itemName': line.itemName,
              'categoryId': line.categoryId,
              'unitPrice': line.unitPrice,
              'quantity': line.quantity,
            },
          )
          .toList(),
      'tickets': order.tickets.map(_ticketToJson).toList(),
    };
  }

  TicketRecord _ticketFromJson(Map<String, dynamic> json) {
    return TicketRecord(
      ticketId: (json['ticketId'] ?? '').toString(),
      rideName: (json['rideName'] ?? '').toString(),
      visitorNumber: int.tryParse((json['visitorNumber'] ?? '0').toString()) ?? 0,
      kind: TicketKind.values.firstWhere(
        (TicketKind kind) => kind.name == (json['kind'] ?? '').toString(),
        orElse: () => TicketKind.adult,
      ),
      date: DateTime.tryParse((json['date'] ?? '').toString()) ?? DateTime.now(),
      timeSlot: (json['timeSlot'] ?? '').toString(),
      price: double.tryParse((json['price'] ?? '0').toString()) ?? 0,
      status: TicketStatus.values.firstWhere(
        (TicketStatus status) =>
            status.name == (json['status'] ?? '').toString(),
        orElse: () => TicketStatus.valid,
      ),
      branchId: (json['branchId'] ?? '').toString(),
      sequenceNo:
          int.tryParse((json['sequenceNo'] ?? '0').toString()) ?? 0,
    );
  }

  Map<String, dynamic> _ticketToJson(TicketRecord ticket) {
    return <String, dynamic>{
      'ticketId': ticket.ticketId,
      'rideName': ticket.rideName,
      'visitorNumber': ticket.visitorNumber,
      'branchId': ticket.branchId,
      'sequenceNo': ticket.sequenceNo,
      'kind': ticket.kind.name,
      'date': ticket.date.toIso8601String(),
      'timeSlot': ticket.timeSlot,
      'price': ticket.price,
      'status': ticket.status.name,
    };
  }
}
