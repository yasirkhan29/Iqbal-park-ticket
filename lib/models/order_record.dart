import 'app_enums.dart';
import 'order_line.dart';
import 'ticket_record.dart';

/// Where the order was placed in the app.
enum OrderSource {
  ticketBooking,
  foodPos,
  unknown,
}

extension OrderSourceX on OrderSource {
  String get label => switch (this) {
        OrderSource.ticketBooking => 'Ticket Booking',
        OrderSource.foodPos => 'Food POS',
        OrderSource.unknown => 'Order',
      };

  static OrderSource fromName(String? raw) {
    final String key = (raw ?? '').trim();
    return OrderSource.values.firstWhere(
      (OrderSource s) => s.name == key,
      orElse: () => OrderSource.unknown,
    );
  }
}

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
    this.source = OrderSource.unknown,
    this.refOrderId,
    this.savedOffline = false,
    this.discount = 0,
    this.deviceName = '',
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
  final OrderSource source;

  /// PKR discount applied at save (Ticket Booking / Food POS).
  final double discount;

  /// Original sale order id when this record is a return.
  final String? refOrderId;

  /// True when the order was queued offline (Hive outbox) at save time.
  /// Kept after later sync so sale reports can split Online vs Offline.
  final bool savedOffline;

  /// Windows computer name of the till PC that saved this order
  /// (empty for orders saved before this was recorded).
  final String deviceName;

  /// Offline sale for reports: explicit flag, or still pending `OFF-` id.
  bool get isOfflineSale =>
      savedOffline || orderId.toUpperCase().startsWith('OFF-');

  String get connectivityLabel => isOfflineSale ? 'Offline' : 'Online';

  int get ticketCount => tickets.length;

  /// Line sum before discount (signed; returns stay negative).
  double get grossTotal => lines.fold<double>(
        0,
        (double sum, OrderLine l) => sum + l.lineTotal,
      );

  /// Net units sold (returns are negative and reduce the total).
  int get netUnitCount => lines.fold<int>(
        0,
        (int sum, OrderLine l) => sum + l.quantity,
      );

  bool get hasReturnLines => lines.any((OrderLine l) => l.quantity < 0);

  bool get isReturnOrder =>
      lines.isNotEmpty && lines.every((OrderLine l) => l.quantity < 0);

  int get returnedUnitCount => lines
      .where((OrderLine l) => l.quantity < 0)
      .fold<int>(0, (int sum, OrderLine l) => sum + l.quantity.abs());

  /// Signed return amount (typically negative).
  double get returnAmount => lines
      .where((OrderLine l) => l.quantity < 0)
      .fold<double>(0, (double sum, OrderLine l) => sum + l.lineTotal);

  OrderRecord copyWith({
    PaymentMethod? paymentMethod,
    List<OrderLine>? lines,
    double? total,
    double? discount,
    String? branchName,
    OrderSource? source,
    String? refOrderId,
    bool clearRefOrderId = false,
    bool? savedOffline,
    String? deviceName,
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
      discount: discount ?? this.discount,
      source: source ?? this.source,
      refOrderId: clearRefOrderId ? null : (refOrderId ?? this.refOrderId),
      savedOffline: savedOffline ?? this.savedOffline,
      deviceName: deviceName ?? this.deviceName,
    );
  }
}
