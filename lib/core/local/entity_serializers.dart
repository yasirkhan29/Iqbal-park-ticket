import 'package:flutter/material.dart';

import '../../models/app_enums.dart';
import '../../models/booking_record.dart';
import '../../models/closing_session.dart';
import '../../models/denomination.dart';
import '../../models/food_menu_item.dart';
import '../../models/food_variant.dart';
import '../../models/item.dart';
import '../../models/order_line.dart';
import '../../models/order_record.dart';
import '../../models/remote_user.dart';
import '../../models/report_entry.dart';
import '../../models/ride_info.dart';
import '../../models/store_settings.dart';
import '../../models/ticket_record.dart';

/// JSON serializers for Hive (Map-based, no code generation).
abstract final class EntitySerializers {
  // --- Orders -------------------------------------------------------------

  static Map<String, dynamic> orderToJson(OrderRecord order) {
    return <String, dynamic>{
      'orderId': order.orderId,
      'branchId': order.branchId,
      'branchName': order.branchName,
      'userId': order.userId,
      'userName': order.userName,
      'createdAt': order.createdAt.toIso8601String(),
      'paymentMethod': order.paymentMethod.name,
      'total': order.total,
      'discount': order.discount,
      'source': order.source.name,
      'savedOffline': order.savedOffline,
      if (order.deviceName.isNotEmpty) 'deviceName': order.deviceName,
      if (order.refOrderId != null && order.refOrderId!.isNotEmpty)
        'refOrderId': order.refOrderId,
      'syncStatus': 'pending',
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
      'tickets': order.tickets.map(ticketToJson).toList(),
    };
  }

  static OrderRecord orderFromJson(Map<String, dynamic> json) {
    return OrderRecord(
      orderId: (json['orderId'] ?? '').toString(),
      branchId: (json['branchId'] ?? '').toString(),
      branchName: (json['branchName'] ?? '').toString(),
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
          .map((Map ticket) => ticketFromJson(Map<String, dynamic>.from(ticket)))
          .toList(),
      total: double.tryParse((json['total'] ?? '0').toString()) ?? 0,
      discount: double.tryParse((json['discount'] ?? '0').toString()) ?? 0,
      source: OrderSourceX.fromName(json['source']?.toString()),
      savedOffline: () {
        if (json['savedOffline'] == true) return true;
        final String id = (json['orderId'] ?? '').toString().toUpperCase();
        return id.startsWith('OFF-');
      }(),
      refOrderId: () {
        final String raw = (json['refOrderId'] ?? '').toString().trim();
        return raw.isEmpty ? null : raw;
      }(),
      deviceName: (json['deviceName'] ?? '').toString(),
    );
  }

  // --- Tickets ------------------------------------------------------------

  static Map<String, dynamic> ticketToJson(TicketRecord ticket) {
    return <String, dynamic>{
      'ticketId': ticket.ticketId,
      'rideName': ticket.rideName,
      'visitorNumber': ticket.visitorNumber,
      'kind': ticket.kind.name,
      'date': ticket.date.toIso8601String(),
      'timeSlot': ticket.timeSlot,
      'price': ticket.price,
      'status': ticket.status.name,
      'branchId': ticket.branchId,
      'sequenceNo': ticket.sequenceNo,
    };
  }

  static TicketRecord ticketFromJson(Map<String, dynamic> json) {
    return TicketRecord(
      ticketId: (json['ticketId'] ?? '').toString(),
      rideName: (json['rideName'] ?? '').toString(),
      visitorNumber:
          int.tryParse((json['visitorNumber'] ?? '0').toString()) ?? 0,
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

  // --- Bookings -----------------------------------------------------------

  static Map<String, dynamic> bookingToJson(BookingRecord booking) {
    return <String, dynamic>{
      'bookingId': booking.bookingId,
      'transactionId': booking.transactionId,
      'customerName': booking.customerName,
      'rideName': booking.rideName,
      'createdAt': booking.createdAt.toIso8601String(),
      'date': booking.date.toIso8601String(),
      'timeSlot': booking.timeSlot,
      'paymentMethod': booking.paymentMethod.name,
      'subtotal': booking.subtotal,
      'tax': booking.tax,
      'discount': booking.discount,
      'finalAmount': booking.finalAmount,
      'tickets': booking.tickets.map(ticketToJson).toList(),
    };
  }

  static BookingRecord bookingFromJson(Map<String, dynamic> json) {
    return BookingRecord(
      bookingId: (json['bookingId'] ?? '').toString(),
      transactionId: (json['transactionId'] ?? '').toString(),
      customerName: (json['customerName'] ?? '').toString(),
      rideName: (json['rideName'] ?? '').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      date: DateTime.tryParse((json['date'] ?? '').toString()) ?? DateTime.now(),
      timeSlot: (json['timeSlot'] ?? '').toString(),
      paymentMethod: PaymentMethod.values.firstWhere(
        (PaymentMethod method) =>
            method.name == (json['paymentMethod'] ?? '').toString(),
        orElse: () => PaymentMethod.cash,
      ),
      subtotal: double.tryParse((json['subtotal'] ?? '0').toString()) ?? 0,
      tax: double.tryParse((json['tax'] ?? '0').toString()) ?? 0,
      discount: double.tryParse((json['discount'] ?? '0').toString()) ?? 0,
      finalAmount:
          double.tryParse((json['finalAmount'] ?? '0').toString()) ?? 0,
      tickets: ((json['tickets'] as List<dynamic>?) ?? const <dynamic>[])
          .whereType<Map>()
          .map((Map ticket) => ticketFromJson(Map<String, dynamic>.from(ticket)))
          .toList(),
    );
  }

  // --- Rides --------------------------------------------------------------

  static Map<String, dynamic> rideToJson(RideInfo ride) {
    return <String, dynamic>{
      'id': ride.id,
      'name': ride.name,
      'category': ride.category,
      'price': ride.price,
      'capacity': ride.capacity,
      'durationMinutes': ride.durationMinutes,
      'status': ride.status.name,
      // ignore: deprecated_member_use
      'accent': ride.accent.value,
    };
  }

  static RideInfo rideFromJson(Map<String, dynamic> json) {
    return RideInfo(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      price: double.tryParse((json['price'] ?? '0').toString()) ?? 0,
      capacity: int.tryParse((json['capacity'] ?? '0').toString()) ?? 0,
      durationMinutes:
          int.tryParse((json['durationMinutes'] ?? '0').toString()) ?? 0,
      status: RideStatus.values.firstWhere(
        (RideStatus status) =>
            status.name == (json['status'] ?? '').toString(),
        orElse: () => RideStatus.open,
      ),
      accent: Color(
        int.tryParse((json['accent'] ?? '4282664067').toString()) ??
            0xFF45D483,
      ),
    );
  }

  // --- Closings -----------------------------------------------------------

  static Map<String, dynamic> closingToJson(ClosingSession session) {
    return <String, dynamic>{
      'id': session.id,
      'userId': session.userId,
      'userName': session.userName,
      'branchId': session.branchId,
      'openedAt': session.openedAt.toIso8601String(),
      'closedAt': session.closedAt.toIso8601String(),
      'notes': session.notes,
      'saleAmount': session.saleAmount,
      'counts': session.counts
          .map(
            (DenominationCount c) => <String, dynamic>{
              'value': c.value,
              'count': c.count,
            },
          )
          .toList(),
      'otherAmounts':
          session.otherAmounts.map((OtherAmount o) => o.toJson()).toList(),
    };
  }

  static ClosingSession closingFromJson(Map<String, dynamic> json) {
    return ClosingSession(
      id: (json['id'] ?? '').toString(),
      userId: (json['userId'] ?? '').toString(),
      userName: (json['userName'] ?? '').toString(),
      branchId: (json['branchId'] ?? '').toString(),
      openedAt: DateTime.tryParse((json['openedAt'] ?? '').toString()) ??
          DateTime.now(),
      closedAt: DateTime.tryParse((json['closedAt'] ?? '').toString()) ??
          DateTime.now(),
      notes: (json['notes'] ?? '').toString(),
      saleAmount: double.tryParse((json['saleAmount'] ?? '0').toString()) ?? 0,
      counts: ((json['counts'] as List<dynamic>?) ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (Map c) => DenominationCount(
              value: int.tryParse((c['value'] ?? '0').toString()) ?? 0,
              count: int.tryParse((c['count'] ?? '0').toString()) ?? 0,
            ),
          )
          .toList(),
      otherAmounts:
          ((json['otherAmounts'] as List<dynamic>?) ?? const <dynamic>[])
              .map(OtherAmount.tryParse)
              .whereType<OtherAmount>()
              .toList(),
    );
  }

  // --- Reports ------------------------------------------------------------

  static Map<String, dynamic> reportToJson(ReportEntry report) {
    return <String, dynamic>{
      'id': report.id,
      'title': report.title,
      'type': report.type,
      'periodLabel': report.periodLabel,
      'totalAmount': report.totalAmount,
      'totalTickets': report.totalTickets,
      'createdAt': report.createdAt.toIso8601String(),
      'notes': report.notes,
    };
  }

  static ReportEntry reportFromJson(Map<String, dynamic> json) {
    return ReportEntry(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      periodLabel: (json['periodLabel'] ?? '').toString(),
      totalAmount:
          double.tryParse((json['totalAmount'] ?? '0').toString()) ?? 0,
      totalTickets:
          int.tryParse((json['totalTickets'] ?? '0').toString()) ?? 0,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      notes: (json['notes'] ?? '').toString(),
    );
  }

  // --- Catalog items ------------------------------------------------------

  static Map<String, dynamic> itemToJson(Item item) => item.toJson();

  static Item itemFromJson(Map<String, dynamic> json) => Item.fromJson(json);

  // --- Food menu cache ----------------------------------------------------

  static Map<String, dynamic> foodItemToJson(FoodMenuItem item) {
    return <String, dynamic>{
      'id': item.id,
      'title': item.title,
      'image': item.imageUrl,
      'category': item.category,
      'category_id': item.categoryId,
      'price': item.price,
      'is_ticket': item.isTicket,
      'variant_list': item.variants
          .map(
            (FoodVariant v) => <String, dynamic>{
              'id': v.id,
              'title': v.title,
              'price': v.price,
            },
          )
          .toList(),
    };
  }

  // --- Users / settings cache (API-shaped) --------------------------------

  static Map<String, dynamic> remoteUserToJson(RemoteUser user) {
    return <String, dynamic>{
      'id': user.id,
      'name': user.name,
      'picture': user.pictureUrl,
      'username': user.username,
      'password': user.passwordHash,
      'role': user.role,
      'permissions': user.permissions,
    };
  }

  static Map<String, dynamic> storeSettingsToJson(StoreSettings settings) {
    return <String, dynamic>{
      'id': settings.id,
      'store_name': settings.storeName,
      'address': settings.address,
      'email': settings.email,
      'phone': settings.phone,
      'logo': settings.logoUrl,
    };
  }
}
