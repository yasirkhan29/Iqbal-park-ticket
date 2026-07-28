import 'package:flutter/material.dart';

import '../core/constants/seed_data.dart';
import '../core/services/booking_service.dart';
import '../core/services/order_persistence_service.dart';
import '../core/services/order_service.dart';
import '../core/services/verification_service.dart';
import '../models/app_enums.dart';
import '../models/booking_draft.dart';
import '../models/booking_record.dart';
import '../models/branch.dart';
import '../models/category.dart';
import '../models/closing_session.dart';
import '../models/denomination.dart';
import '../models/item.dart';
import '../models/order_line.dart';
import '../models/order_record.dart';
import '../models/park_ticket_package.dart';
import '../models/report_entry.dart';
import '../models/ride_info.dart';
import '../models/staff_user.dart';
import '../models/ticket_settings.dart';
import '../models/verification_result.dart';

class AppController extends ChangeNotifier {
  AppController({
    OrderService? orderService,
    OrderPersistenceService? orderPersistenceService,
    BookingService? bookingService,
    VerificationService? verificationService,
  })  : _orderService = orderService ?? OrderService(),
        _orderPersistenceService =
            orderPersistenceService ?? OrderPersistenceService(),
        _bookingService = bookingService ?? BookingService(),
        _verificationService = verificationService ?? VerificationService(),
        _rides = SeedData.rides();

  final OrderService _orderService;
  final OrderPersistenceService _orderPersistenceService;
  final BookingService _bookingService;
  final VerificationService _verificationService;

  // Server-provided reference data (read only in the UI).
  final List<Item> _items = SeedData.items;
  final List<ItemCategory> _categories = SeedData.categories;
  final List<StaffUser> _users = SeedData.users;
  final List<Branch> _branches = SeedData.branches;
  final TicketSettings _ticketSettings = SeedData.ticketSettings;
  final List<Denomination> _denominations = SeedData.denominations;

  // Legacy mutable data (rides / bookings / reports).
  final List<RideInfo> _rides;
  final List<BookingRecord> _bookings = <BookingRecord>[];
  final List<ReportEntry> _reports = <ReportEntry>[];

  // New order flow data.
  final List<OrderRecord> _orders = <OrderRecord>[];
  final List<ClosingSession> _closings = <ClosingSession>[];

  int _orderSeed = 1001;
  int _ticketSeed = 5001;
  int _closingSeed = 1;
  int _bookingSeed = 1;
  int _transactionSeed = 1;
  int _rideSeed = 5;
  int _reportSeed = 1;

  bool _isLoggedIn = false;
  StaffUser? _currentUser;
  String _currentBranchId = SeedData.branches.first.id;
  DateTime? _sessionOpenedAt;

  AppSection _section = AppSection.dashboard;
  ThemeMode _themeMode = ThemeMode.dark;

  // --- Getters ------------------------------------------------------------
  bool get isLoggedIn => _isLoggedIn;
  StaffUser? get currentUser => _currentUser;
  String get operatorName => _currentUser?.displayName ?? 'Operator';
  String get currentBranchId => _currentBranchId;
  Branch get currentBranch =>
      _branches.firstWhere((Branch b) => b.id == _currentBranchId);
  DateTime? get sessionOpenedAt => _sessionOpenedAt;

  AppSection get section => _section;
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  List<Item> get items => List<Item>.unmodifiable(_items);
  List<ItemCategory> get categories =>
      List<ItemCategory>.unmodifiable(_categories);
  List<StaffUser> get users => List<StaffUser>.unmodifiable(_users);
  List<Branch> get branches => List<Branch>.unmodifiable(_branches);
  List<OrderRecord> get orders => List<OrderRecord>.unmodifiable(_orders);
  List<ClosingSession> get closings =>
      List<ClosingSession>.unmodifiable(_closings);
  TicketSettings get ticketSettings => _ticketSettings;
  List<Denomination> get denominations => _denominations;

  List<RideInfo> get rides => List<RideInfo>.unmodifiable(_rides);
  List<BookingRecord> get bookings =>
      List<BookingRecord>.unmodifiable(_bookings);
  List<ReportEntry> get reports => List<ReportEntry>.unmodifiable(_reports);

  Future<void> loadPersistedOrders() async {
    try {
      final List<OrderRecord> persisted =
          await _orderPersistenceService.loadOrders();
      _orders
        ..clear()
        ..addAll(persisted);
      _ticketSeed = 5001 +
          _orders.fold<int>(
            0,
            (int sum, OrderRecord order) => sum + order.tickets.length,
          );
      notifyListeners();
    } catch (error, stackTrace) {
      debugPrint('AppController.loadPersistedOrders failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  List<ParkTicketPackage> get parkTicketPackages => const <ParkTicketPackage>[
        ParkTicketPackage(
          id: 'park-standard',
          name: 'Standard Entry',
          description: 'General park access for one visitor.',
          price: 800,
          accent: Color(0xFF45D483),
          inclusions: <String>['Park entry', 'Access to common areas'],
        ),
        ParkTicketPackage(
          id: 'park-family',
          name: 'Family Pass',
          description: 'Best value package for groups and families.',
          price: 2400,
          accent: Color(0xFF5CD6FF),
          inclusions: <String>[
            'Entry for family group',
            'Priority counter support'
          ],
        ),
        ParkTicketPackage(
          id: 'park-vip',
          name: 'VIP Access',
          description: 'Premium park access with lounge benefits.',
          price: 1800,
          accent: Color(0xFFAF7CFF),
          inclusions: <String>['Fast entry', 'VIP zone access'],
        ),
      ];

  // --- Auth / session -----------------------------------------------------
  void login(String username) {
    final String normalized = username.trim().toLowerCase();
    _currentUser = _users.firstWhere(
      (StaffUser u) => u.username.toLowerCase() == normalized,
      orElse: () => _users.first,
    );
    _currentBranchId = _currentUser!.branchId;
    _sessionOpenedAt = DateTime.now();
    _isLoggedIn = true;
    _section = AppSection.dashboard;
    notifyListeners();
  }

  void loginStaffUser(StaffUser user) {
    _currentUser = user;
    _currentBranchId = _branches.any((Branch branch) => branch.id == user.branchId)
        ? user.branchId
        : _branches.first.id;
    _sessionOpenedAt = DateTime.now();
    _isLoggedIn = true;
    _section = AppSection.dashboard;
    notifyListeners();
  }

  void logout() {
    _isLoggedIn = false;
    _currentUser = null;
    _sessionOpenedAt = null;
    _section = AppSection.dashboard;
    notifyListeners();
  }

  void setBranch(String branchId) {
    if (_branches.any((Branch b) => b.id == branchId)) {
      _currentBranchId = branchId;
      notifyListeners();
    }
  }

  void setSection(AppSection section) {
    _section = section;
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
  }

  void toggleThemeMode() {
    _themeMode =
        _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
  }

  // --- Orders (new flow) --------------------------------------------------
  OrderRecord placeOrder({
    required Map<String, int> quantities,
    required PaymentMethod paymentMethod,
  }) {
    final OrderRecord order = _orderService.createOrder(
      orderSeed: _orderSeed,
      ticketSeed: _ticketSeed,
      branchId: _currentBranchId,
      userId: _currentUser?.id ?? 'u-guest',
      userName: operatorName,
      paymentMethod: paymentMethod,
      quantities: quantities,
      catalog: _items,
    );
    _orders.insert(0, order);
    _orderSeed++;
    _ticketSeed += order.tickets.length;
    _persistOrders();
    notifyListeners();
    return order;
  }

  /// Updates an existing order's payment method and/or line quantities.
  /// Lines whose quantity drops to zero are removed and the total is
  /// recomputed. Returns the updated record, or null if not found.
  OrderRecord? updateOrder({
    required String orderId,
    PaymentMethod? paymentMethod,
    Map<String, int>? lineQuantities,
  }) {
    final int index =
        _orders.indexWhere((OrderRecord o) => o.orderId == orderId);
    if (index < 0) return null;

    final OrderRecord old = _orders[index];
    List<OrderLine> lines = old.lines;
    if (lineQuantities != null) {
      lines = old.lines
          .map((OrderLine l) => OrderLine(
                itemId: l.itemId,
                itemName: l.itemName,
                categoryId: l.categoryId,
                unitPrice: l.unitPrice,
                quantity: lineQuantities[l.itemId] ?? l.quantity,
              ))
          .where((OrderLine l) => l.quantity > 0)
          .toList();
    }
    final double total =
        lines.fold<double>(0, (double a, OrderLine l) => a + l.lineTotal);

    final OrderRecord updated = old.copyWith(
      paymentMethod: paymentMethod,
      lines: lines,
      total: total,
    );
    _orders[index] = updated;
    _persistOrders();
    notifyListeners();
    return updated;
  }

  void deleteOrder(String orderId) {
    _orders.removeWhere((OrderRecord o) => o.orderId == orderId);
    _persistOrders();
    notifyListeners();
  }

  void addPlacedOrder(OrderRecord order) {
    _orders.insert(0, order);
    _ticketSeed += order.tickets.length;
    _persistOrders();
    notifyListeners();
  }

  void _persistOrders() {
    _orderPersistenceService.saveOrders(_orders).catchError((Object error) {
      debugPrint('AppController._persistOrders failed: $error');
    });
  }

  // --- Closing session ----------------------------------------------------
  ClosingSession recordClosing({
    required List<DenominationCount> counts,
    required String notes,
  }) {
    final DateTime now = DateTime.now();
    final ClosingSession session = ClosingSession(
      id: 'CL-$_closingSeed',
      userId: _currentUser?.id ?? 'u-guest',
      userName: operatorName,
      branchId: _currentBranchId,
      openedAt: _sessionOpenedAt ?? now,
      closedAt: now,
      counts: counts,
      notes: notes,
    );
    _closings.insert(0, session);
    _closingSeed++;
    notifyListeners();
    return session;
  }

  void deleteClosing(String closingId) {
    _closings.removeWhere((ClosingSession s) => s.id == closingId);
    notifyListeners();
  }

  // --- Legacy: rides ------------------------------------------------------
  void updateRideStatus(String rideId, RideStatus status) {
    final int index = _rides.indexWhere((RideInfo ride) => ride.id == rideId);
    if (index < 0) return;
    _rides[index] = _rides[index].copyWith(status: status);
    notifyListeners();
  }

  void addRide({
    required String name,
    required String category,
    required double price,
    required int capacity,
    required int durationMinutes,
    required RideStatus status,
  }) {
    const List<Color> accents = <Color>[
      Color(0xFF45D483),
      Color(0xFF5CD6FF),
      Color(0xFFFFB155),
      Color(0xFFAF7CFF),
      Color(0xFFFB8C93),
    ];
    _rides.insert(
      0,
      RideInfo(
        id: 'ride-${_rideSeed++}',
        name: name.trim(),
        category: category.trim(),
        price: price,
        capacity: capacity,
        durationMinutes: durationMinutes,
        status: status,
        accent: accents[_rides.length % accents.length],
      ),
    );
    notifyListeners();
  }

  // --- Legacy: bookings ---------------------------------------------------
  BookingRecord createBooking(BookingDraft draft) {
    final RideInfo ride =
        _rides.firstWhere((RideInfo item) => item.id == draft.rideId);
    final BookingRecord booking = _bookingService.createBooking(
      draft: draft,
      ride: ride,
      bookingSeed: _bookingSeed,
      transactionSeed: _transactionSeed,
      ticketSeed: _ticketSeed,
    );

    _bookings.insert(0, booking);
    _bookingSeed++;
    _transactionSeed++;
    _ticketSeed += booking.tickets.length;
    notifyListeners();
    return booking;
  }

  BookingRecord createParkTicketBooking({
    required ParkTicketPackage package,
    required String customerName,
    required int adultCount,
    required int childCount,
    required int vipCount,
    required DateTime date,
    required String timeSlot,
    required PaymentMethod paymentMethod,
    required String couponCode,
  }) {
    final RideInfo parkEntry = RideInfo(
      id: package.id,
      name: package.name,
      category: 'Park Entry',
      price: package.price,
      capacity: 9999,
      durationMinutes: 0,
      status: RideStatus.open,
      accent: package.accent,
    );

    final BookingRecord booking = _bookingService.createBooking(
      draft: BookingDraft(
        rideId: package.id,
        customerName: customerName,
        adultCount: adultCount,
        childCount: childCount,
        vipCount: vipCount,
        date: date,
        timeSlot: timeSlot,
        paymentMethod: paymentMethod,
        couponCode: couponCode,
      ),
      ride: parkEntry,
      bookingSeed: _bookingSeed,
      transactionSeed: _transactionSeed,
      ticketSeed: _ticketSeed,
    );

    _bookings.insert(0, booking);
    _bookingSeed++;
    _transactionSeed++;
    _ticketSeed += booking.tickets.length;
    notifyListeners();
    return booking;
  }

  VerificationResult verifyTicket(String ticketId) {
    final VerificationOutcome outcome = _verificationService.verify(
      bookings: _bookings,
      ticketId: ticketId,
    );
    if (outcome.bookingIndex != null && outcome.updatedBooking != null) {
      _bookings[outcome.bookingIndex!] = outcome.updatedBooking!;
      notifyListeners();
    }
    return outcome.result;
  }

  // --- Legacy: saved reports (Reports screen) -----------------------------
  void addReport({
    required String title,
    required String type,
    required String periodLabel,
    String notes = '',
    double? totalAmount,
    int? totalTickets,
  }) {
    final double amount = totalAmount ??
        _bookings.fold<double>(
          0,
          (double sum, BookingRecord booking) => sum + booking.finalAmount,
        );
    final int tickets = totalTickets ??
        _bookings.fold<int>(
          0,
          (int sum, BookingRecord booking) => sum + booking.tickets.length,
        );

    _reports.insert(
      0,
      ReportEntry(
        id: 'RP-${_reportSeed++}',
        title: title.trim(),
        type: type,
        periodLabel: periodLabel.trim(),
        totalAmount: amount,
        totalTickets: tickets,
        createdAt: DateTime.now(),
        notes: notes.trim(),
      ),
    );
    notifyListeners();
  }

  void updateReport({
    required String reportId,
    String? title,
    String? type,
    String? periodLabel,
    String? notes,
  }) {
    final int index =
        _reports.indexWhere((ReportEntry r) => r.id == reportId);
    if (index < 0) return;
    final ReportEntry old = _reports[index];
    _reports[index] = ReportEntry(
      id: old.id,
      title: (title ?? old.title).trim(),
      type: type ?? old.type,
      periodLabel: (periodLabel ?? old.periodLabel).trim(),
      totalAmount: old.totalAmount,
      totalTickets: old.totalTickets,
      createdAt: old.createdAt,
      notes: (notes ?? old.notes).trim(),
    );
    notifyListeners();
  }

  void deleteReport(String reportId) {
    _reports.removeWhere((ReportEntry r) => r.id == reportId);
    notifyListeners();
  }
}
