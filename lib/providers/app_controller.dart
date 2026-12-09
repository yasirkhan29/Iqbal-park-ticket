import 'package:flutter/material.dart';

import '../core/config/api_config.dart';
import '../core/constants/seed_data.dart';
import '../core/services/booking_service.dart';
import '../core/services/hostname_service.dart';
import '../core/services/hive_local_store.dart';
import '../core/services/lan_hub_client.dart';
import '../core/services/order_persistence_service.dart';
import '../core/services/order_service.dart';
import '../core/services/sync_service.dart';
import '../core/services/ticket_sequence_service.dart';
import '../core/services/verification_service.dart';
import '../core/utils/trusted_clock.dart';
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
import '../models/sync_envelope.dart';
import '../models/ticket_record.dart';
import '../models/ticket_settings.dart';
import '../models/verification_result.dart';
import '../core/local/entity_serializers.dart';

class AppController extends ChangeNotifier {
  AppController({
    OrderService? orderService,
    OrderPersistenceService? orderPersistenceService,
    BookingService? bookingService,
    VerificationService? verificationService,
    required HiveLocalStore store,
    SyncService? syncService,
    TicketSequenceService? ticketSequence,
    LanHubClient? lanHub,
  })  : _orderService = orderService ?? OrderService(),
        _legacyOrderPersistence =
            orderPersistenceService ?? OrderPersistenceService(),
        _bookingService = bookingService ?? BookingService(),
        _verificationService = verificationService ?? VerificationService(),
        _store = store,
        _syncService = syncService,
        _ticketSequence = ticketSequence ?? TicketSequenceService(store),
        _lanHub = lanHub ?? LanHubClient(),
        _rides = <RideInfo>[];

  final OrderService _orderService;
  final OrderPersistenceService _legacyOrderPersistence;
  final BookingService _bookingService;
  final VerificationService _verificationService;
  final HiveLocalStore _store;
  final SyncService? _syncService;
  final TicketSequenceService _ticketSequence;
  final LanHubClient _lanHub;

  // Server-provided reference data (categories/users stay shared).
  // Items are per-user and persisted in Hive.
  final List<Item> _items = <Item>[];
  final List<ItemCategory> _categories = SeedData.categories;
  /// Real staff from the user directory (cloud API / LAN hub / Hive cache).
  final List<StaffUser> _users = <StaffUser>[];
  final List<Branch> _branches = <Branch>[];
  final TicketSettings _ticketSettings = SeedData.ticketSettings;
  final List<Denomination> _denominations = SeedData.denominations;

  // Mutable operational data — backed by Hive.
  final List<RideInfo> _rides;
  final List<BookingRecord> _bookings = <BookingRecord>[];
  final List<ReportEntry> _reports = <ReportEntry>[];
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
  bool _hiveReady = false;
  StaffUser? _currentUser;
  String _currentBranchId = SeedData.branches.first.id;
  DateTime? _sessionOpenedAt;

  AppSection _section = AppSection.dashboard;
  ThemeMode _themeMode = ThemeMode.light;

  // --- Getters ------------------------------------------------------------
  bool get isLoggedIn => _isLoggedIn;
  bool get hiveReady => _hiveReady;
  StaffUser? get currentUser => _currentUser;
  String get operatorName => _currentUser?.displayName ?? 'Operator';
  String get currentBranchId => _currentBranchId;
  Branch get currentBranch {
    if (_branches.isEmpty) {
      return const Branch(
        id: 'br-1',
        name: 'Main Branch',
        city: '',
        address: '',
      );
    }
    return _branches.firstWhere(
      (Branch b) => b.id == _currentBranchId,
      orElse: () => _branches.first,
    );
  }
  DateTime? get sessionOpenedAt => _sessionOpenedAt;

  AppSection get section => _section;
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  List<Item> get items {
    final String? uid = _currentUser?.id;
    if (uid == null || uid.isEmpty) {
      return const <Item>[];
    }
    return List<Item>.unmodifiable(
      _items.where((Item i) => i.ownerId == uid),
    );
  }

  List<ItemCategory> get categories =>
      List<ItemCategory>.unmodifiable(_categories);
  /// Users for report filters: the live user directory plus anyone who has
  /// orders / closings on this PC (e.g. synced from LAN clients) but is not
  /// in the directory any more.
  List<StaffUser> get users {
    final Map<String, StaffUser> byId = <String, StaffUser>{
      for (final StaffUser u in _users)
        if (u.id.isNotEmpty) u.id: u,
    };
    void addSeen(String id, String name) {
      if (id.isEmpty || byId.containsKey(id)) return;
      byId[id] = StaffUser(
        id: id,
        username: id,
        displayName: name.trim().isEmpty ? id : name.trim(),
        role: 'Staff',
        branchId: '',
      );
    }

    for (final OrderRecord o in _orders) {
      addSeen(o.userId, o.userName);
    }
    for (final ClosingSession s in _closings) {
      addSeen(s.userId, s.userName);
    }
    final List<StaffUser> list = byId.values.toList()
      ..sort(
        (StaffUser a, StaffUser b) => a.displayName
            .toLowerCase()
            .compareTo(b.displayName.toLowerCase()),
      );
    return List<StaffUser>.unmodifiable(list);
  }

  /// Replace the staff list with users loaded from the user directory.
  void setDirectoryUsers(List<StaffUser> users) {
    _users
      ..clear()
      ..addAll(users);
    notifyListeners();
  }

  /// Display name for [userId] (directory first, then order history).
  String? userNameFor(String? userId) {
    if (userId == null || userId.isEmpty) return null;
    for (final StaffUser u in users) {
      if (u.id == userId) return u.displayName;
    }
    return userId;
  }

  List<Branch> get branches => List<Branch>.unmodifiable(_branches);

  /// Orders for the logged-in user only (booth screens).
  List<OrderRecord> get orders {
    final String? uid = _currentUser?.id;
    if (uid == null || uid.isEmpty) {
      return const <OrderRecord>[];
    }
    return List<OrderRecord>.unmodifiable(
      _orders.where((OrderRecord o) => o.userId == uid),
    );
  }

  /// Every order stored on this PC (LAN clients + this till). Use for reports.
  List<OrderRecord> get allOrders =>
      List<OrderRecord>.unmodifiable(_orders);

  /// Closings for the logged-in user only.
  List<ClosingSession> get closings {
    final String? uid = _currentUser?.id;
    if (uid == null || uid.isEmpty) {
      return const <ClosingSession>[];
    }
    return List<ClosingSession>.unmodifiable(
      _closings.where((ClosingSession s) => s.userId == uid),
    );
  }

  /// Every closing stored on this PC. Use for reports on the server till.
  List<ClosingSession> get allClosings =>
      List<ClosingSession>.unmodifiable(_closings);
  TicketSettings get ticketSettings => _ticketSettings;
  List<Denomination> get denominations => _denominations;

  List<RideInfo> get rides => List<RideInfo>.unmodifiable(_rides);
  List<BookingRecord> get bookings =>
      List<BookingRecord>.unmodifiable(_bookings);
  List<ReportEntry> get reports => List<ReportEntry>.unmodifiable(_reports);

  /// Hydrate all mutable state from Hive (and migrate old SharedPreferences once).
  Future<void> loadFromHive() async {
    try {
      final List<Branch> storedBranches = _store.loadBranches();
      _branches
        ..clear()
        ..addAll(storedBranches.isEmpty ? SeedData.branches : storedBranches);
      if (storedBranches.isEmpty) {
        for (final Branch branch in _branches) {
          await _store.saveBranch(branch);
        }
      }
      if (_branches.isNotEmpty &&
          !_branches.any((Branch b) => b.id == _currentBranchId)) {
        _currentBranchId = _branches.first.id;
      }

      List<OrderRecord> orders = _store.loadOrders();
      if (orders.isEmpty) {
        // One-time migration from SharedPreferences.
        final List<OrderRecord> legacy =
            await _legacyOrderPersistence.loadOrders();
        if (legacy.isNotEmpty) {
          await _store.saveOrders(legacy);
          orders = legacy;
        }
      }

      _orders
        ..clear()
        ..addAll(orders);

      _bookings
        ..clear()
        ..addAll(_store.loadBookings());

      _closings
        ..clear()
        ..addAll(_store.loadClosings());

      _reports
        ..clear()
        ..addAll(_store.loadReports());

      _items
        ..clear()
        ..addAll(_store.loadItems());

      final List<RideInfo> storedRides = _store.loadRides();
      if (storedRides.isEmpty && !_store.ridesSeeded) {
        final List<RideInfo> seed = SeedData.rides();
        await _store.saveRides(seed);
        await _store.markRidesSeeded();
        _rides
          ..clear()
          ..addAll(seed);
      } else {
        _rides
          ..clear()
          ..addAll(storedRides.isEmpty ? SeedData.rides() : storedRides);
      }

      _orderSeed = _store.readSeed('order_seed', 1001 + _orders.length);
      _ticketSeed = _store.readSeed(
        'ticket_seed',
        5001 +
            _orders.fold<int>(
              0,
              (int sum, OrderRecord order) => sum + order.tickets.length,
            ) +
            _bookings.fold<int>(
              0,
              (int sum, BookingRecord booking) => sum + booking.tickets.length,
            ),
      );
      _closingSeed = _store.readSeed('closing_seed', 1 + _closings.length);
      _bookingSeed = _store.readSeed('booking_seed', 1 + _bookings.length);
      _transactionSeed =
          _store.readSeed('transaction_seed', 1 + _bookings.length);
      _rideSeed = _store.readSeed('ride_seed', 5 + _rides.length);
      _reportSeed = _store.readSeed('report_seed', 1 + _reports.length);
      await _hydrateTicketSequence();

      _hiveReady = true;
      notifyListeners();
    } catch (error, stackTrace) {
      debugPrint('AppController.loadFromHive failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (_rides.isEmpty) {
        _rides.addAll(SeedData.rides());
      }
      _hiveReady = true;
      notifyListeners();
    }
  }

  @Deprecated('Use loadFromHive')
  Future<void> loadPersistedOrders() => loadFromHive();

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
    final List<StaffUser> pool = _users.isEmpty ? SeedData.users : _users;
    _currentUser = pool.firstWhere(
      (StaffUser u) => u.username.toLowerCase() == normalized,
      orElse: () => pool.first,
    );
    _currentBranchId = _currentUser!.branchId;
    _sessionOpenedAt = DateTime.now();
    _isLoggedIn = true;
    _openHomeSection();
    _ensureUserCatalogSeeded();
    notifyListeners();
  }

  void loginStaffUser(StaffUser user) {
    _currentUser = user;
    _currentBranchId = _branches.any((Branch branch) => branch.id == user.branchId)
        ? user.branchId
        : _branches.first.id;
    _sessionOpenedAt = DateTime.now();
    _isLoggedIn = true;
    _openHomeSection();
    _ensureUserCatalogSeeded();
    notifyListeners();
  }

  void _openHomeSection() {
    final List<String> permissions =
        _currentUser?.permissions ?? const <String>[];
    final List<AppSection> allowed =
        AppSectionX.menuSectionsFor(permissions);
    if (allowed.contains(AppSection.dashboard)) {
      _section = AppSection.dashboard;
    } else if (allowed.isNotEmpty) {
      _section = allowed.first;
    } else {
      _section = AppSection.settings;
    }
  }

  void logout({bool notify = true}) {
    _isLoggedIn = false;
    _currentUser = null;
    _sessionOpenedAt = null;
    _section = AppSection.dashboard;
    if (notify) {
      notifyListeners();
    }
  }

  void setBranch(String branchId) {
    if (_branches.any((Branch b) => b.id == branchId)) {
      _currentBranchId = branchId;
      notifyListeners();
    }
  }

  String branchNameFor(String branchId) {
    final int index = _branches.indexWhere((Branch b) => b.id == branchId);
    if (index < 0) return branchId.isEmpty ? '—' : branchId;
    return _branches[index].name;
  }

  Branch addBranch({
    required String name,
    required String city,
    required String address,
    String phone = '',
  }) {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Branch name is required');
    }
    final Branch branch = Branch(
      id: 'br-${DateTime.now().millisecondsSinceEpoch}',
      name: trimmed,
      city: city.trim(),
      address: address.trim(),
      phone: phone.trim(),
    );
    _branches.add(branch);
    _branches.sort(
      (Branch a, Branch b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    _store.saveBranch(branch);
    notifyListeners();
    return branch;
  }

  void updateBranch(Branch branch) {
    final int index = _branches.indexWhere((Branch b) => b.id == branch.id);
    if (index < 0) return;
    final String trimmed = branch.name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Branch name is required');
    }
    final Branch updated = branch.copyWith(
      name: trimmed,
      city: branch.city.trim(),
      address: branch.address.trim(),
      phone: branch.phone.trim(),
    );
    _branches[index] = updated;
    _branches.sort(
      (Branch a, Branch b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    _store.saveBranch(updated);
    notifyListeners();
  }

  /// Returns false if delete was blocked (last branch or not found).
  bool deleteBranch(String branchId) {
    if (_branches.length <= 1) return false;
    final int index = _branches.indexWhere((Branch b) => b.id == branchId);
    if (index < 0) return false;
    _branches.removeAt(index);
    _store.deleteBranch(branchId);
    if (_currentBranchId == branchId) {
      _currentBranchId = _branches.first.id;
    }
    notifyListeners();
    return true;
  }

  // --- Catalog items (per logged-in user) ---------------------------------

  void _ensureUserCatalogSeeded() {
    final String? uid = _currentUser?.id;
    if (uid == null || uid.isEmpty) return;
    if (_store.itemsSeededForUser(uid)) return;
    if (_items.any((Item i) => i.ownerId == uid)) {
      _store.markItemsSeededForUser(uid);
      return;
    }
    for (final Item seed in SeedData.items) {
      final Item owned = seed.copyWith(
        id: '$uid-${seed.id}',
        ownerId: uid,
      );
      _items.add(owned);
      _store.saveItem(owned).catchError((Object error) {
        debugPrint('AppController seed item failed: $error');
      });
    }
    _store.markItemsSeededForUser(uid);
  }

  Item addItem({
    required String name,
    required String categoryId,
    required double price,
    Color accent = const Color(0xFF5CD6FF),
    String imageUrl = '',
    bool isActive = true,
  }) {
    final String? uid = _currentUser?.id;
    if (uid == null || uid.isEmpty) {
      throw StateError('Login required to add items');
    }
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Item name is required');
    }
    if (price < 0) {
      throw ArgumentError('Price cannot be negative');
    }
    if (!_categories.any((ItemCategory c) => c.id == categoryId)) {
      throw ArgumentError('Invalid category');
    }
    final Item item = Item(
      id: 'it-$uid-${DateTime.now().millisecondsSinceEpoch}',
      name: trimmed,
      categoryId: categoryId,
      price: price,
      accent: accent,
      imageUrl: imageUrl.trim(),
      isActive: isActive,
      ownerId: uid,
    );
    _items.insert(0, item);
    _store.saveItem(item).catchError((Object error) {
      debugPrint('AppController.addItem failed: $error');
    });
    notifyListeners();
    return item;
  }

  Item? updateItem(Item item) {
    final String? uid = _currentUser?.id;
    if (uid == null || uid.isEmpty) return null;
    final int index = _items.indexWhere((Item i) => i.id == item.id);
    if (index < 0) return null;
    if (_items[index].ownerId != uid) return null;
    final String trimmed = item.name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Item name is required');
    }
    if (item.price < 0) {
      throw ArgumentError('Price cannot be negative');
    }
    final Item updated = item.copyWith(
      name: trimmed,
      ownerId: uid,
      imageUrl: item.imageUrl.trim(),
    );
    _items[index] = updated;
    _store.saveItem(updated).catchError((Object error) {
      debugPrint('AppController.updateItem failed: $error');
    });
    notifyListeners();
    return updated;
  }

  bool deleteItem(String itemId) {
    final String? uid = _currentUser?.id;
    if (uid == null || uid.isEmpty) return false;
    final int index = _items.indexWhere((Item i) => i.id == itemId);
    if (index < 0) return false;
    if (_items[index].ownerId != uid) return false;
    _items.removeAt(index);
    _store.deleteItem(itemId).catchError((Object error) {
      debugPrint('AppController.deleteItem failed: $error');
    });
    notifyListeners();
    return true;
  }

  void setSection(AppSection section) {
    final List<String> permissions =
        _currentUser?.permissions ?? const <String>[];
    if (!section.isAllowedBy(permissions) && section.showInMenu) {
      return;
    }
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
  Future<OrderRecord> placeOrder({
    required Map<String, int> quantities,
    required PaymentMethod paymentMethod,
  }) async {
    final int ticketCount = quantities.values.fold<int>(
      0,
      (int sum, int qty) => sum + (qty > 0 ? qty : 0),
    );
    final List<AllocatedTicketNumber> ticketNos =
        await allocateBranchTicketNumbers(
      branchId: _currentBranchId,
      count: ticketCount,
    );
    final OrderRecord order = _orderService.createOrder(
      orderSeed: _orderSeed,
      branchId: _currentBranchId,
      branchName: currentBranch.name,
      userId: _currentUser?.id ?? 'u-guest',
      userName: operatorName,
      paymentMethod: paymentMethod,
      quantities: quantities,
      catalog: items.toList(),
      allocatedTickets: ticketNos,
    );
    _orders.insert(0, order);
    _orderSeed++;
    _persistOrder(order);
    _enqueueSync(
      SyncEntityType.order,
      order.orderId,
      EntitySerializers.orderToJson(order),
    );
    notifyListeners();
    return order;
  }

  OrderRecord? updateOrder({
    required String orderId,
    PaymentMethod? paymentMethod,
    Map<String, int>? lineQuantities,
  }) {
    final String? uid = _currentUser?.id;
    final int index =
        _orders.indexWhere((OrderRecord o) => o.orderId == orderId);
    if (index < 0) return null;
    if (uid != null &&
        uid.isNotEmpty &&
        _orders[index].userId != uid) {
      return null;
    }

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
    _persistOrder(updated);
    _enqueueSync(
      SyncEntityType.order,
      updated.orderId,
      EntitySerializers.orderToJson(updated),
    );
    notifyListeners();
    return updated;
  }

  void deleteOrder(String orderId) {
    final String? uid = _currentUser?.id;
    final int index =
        _orders.indexWhere((OrderRecord o) => o.orderId == orderId);
    if (index < 0) return;
    if (uid != null &&
        uid.isNotEmpty &&
        _orders[index].userId != uid) {
      return;
    }
    _orders.removeAt(index);
    _store.deleteOrder(orderId).catchError((Object error) {
      debugPrint('AppController.deleteOrder failed: $error');
    });
    notifyListeners();
  }

  static final String _deviceName = const HostnameService().localHostname();

  /// Tag an order with this till PC (for the Operator Log).
  OrderRecord _withDevice(OrderRecord order) => order.deviceName.isEmpty
      ? order.copyWith(deviceName: _deviceName)
      : order;

  void addPlacedOrder(OrderRecord placed) {
    final OrderRecord order = _withDevice(placed);
    _orders.insert(0, order);
    // Ticket numbers are allocated via [allocateBranchTicketNumbers] before
    // the order is built — do not bump the legacy global seed here (that was
    // causing gaps / “missing” numbers on bulk prints).
    _persistOrder(order);
    _enqueueSync(
      SyncEntityType.order,
      order.orderId,
      EntitySerializers.orderToJson(order),
    );
    notifyListeners();
  }

  /// How many units of [itemId] were already returned against [orderId].
  int returnedQtyForOrderItem(String orderId, String itemId) {
    int sum = 0;
    for (final OrderRecord o in _orders) {
      if (o.refOrderId != orderId) continue;
      for (final OrderLine l in o.lines) {
        if (l.itemId == itemId && l.quantity < 0) {
          sum += l.quantity.abs();
        }
      }
    }
    return sum;
  }

  /// Max units still returnable for a sale line on [order].
  int returnableQty(OrderRecord order, OrderLine line) {
    if (line.quantity <= 0) return 0;
    final int already = returnedQtyForOrderItem(order.orderId, line.itemId);
    final int left = line.quantity - already;
    return left < 0 ? 0 : left;
  }

  /// Creates a Hive-backed return order linked to [original].
  /// [returnQtys] maps itemId → positive units to return.
  Future<OrderRecord?> createReturnFromOrder({
    required OrderRecord original,
    required Map<String, int> returnQtys,
  }) async {
    final List<OrderLine> returnLines = <OrderLine>[];
    for (final OrderLine line in original.lines) {
      if (line.quantity <= 0) continue;
      final int want = returnQtys[line.itemId] ?? 0;
      if (want <= 0) continue;
      final int max = returnableQty(original, line);
      final int qty = want > max ? max : want;
      if (qty <= 0) continue;
      returnLines.add(
        OrderLine(
          itemId: line.itemId,
          itemName: line.itemName,
          categoryId: line.categoryId,
          unitPrice: line.unitPrice,
          quantity: -qty,
        ),
      );
    }
    if (returnLines.isEmpty) return null;

    final DateTime now = DateTime.now();
    final String id =
        'RET-${now.millisecondsSinceEpoch}-${original.orderId.hashCode.abs()}';
    final double total = returnLines.fold<double>(
      0,
      (double s, OrderLine l) => s + l.lineTotal,
    );
    final OrderRecord ret = OrderRecord(
      orderId: id,
      branchId: original.branchId,
      branchName: original.branchName,
      userId: _currentUser?.id ?? original.userId,
      userName: operatorName,
      createdAt: now,
      paymentMethod: original.paymentMethod,
      lines: returnLines,
      tickets: const <TicketRecord>[],
      total: total,
      source: original.source,
      refOrderId: original.orderId,
    );
    await addPlacedOrderAndWait(ret);
    return ret;
  }

  /// Null when the PC clock is on today's date; otherwise why a sale is
  /// blocked (entries only for the current day).
  String? saleClockError() => TrustedClock.checkSaleAllowed(_store);

  /// Persist immediately to Hive and keep UI in sync (sales + returns).
  Future<void> addPlacedOrderAndWait(OrderRecord placed) async {
    final OrderRecord order = _withDevice(placed);
    _orders.insert(0, order);
    try {
      await _store.saveOrder(order);
      await _store.writeSeed('order_seed', _orderSeed);
      await _store.writeSeed('ticket_seed', _ticketSeed);
    } catch (error) {
      debugPrint('AppController.addPlacedOrderAndWait failed: $error');
    }
    _enqueueSync(
      SyncEntityType.order,
      order.orderId,
      EntitySerializers.orderToJson(order),
    );
    notifyListeners();
  }

  /// Swap an offline order id for the server-backed record after sync.
  Future<void> replacePlacedOrder({
    required String oldOrderId,
    required OrderRecord order,
  }) async {
    order = _withDevice(order);
    final int index =
        _orders.indexWhere((OrderRecord o) => o.orderId == oldOrderId);
    if (index >= 0) {
      _orders[index] = order;
    } else {
      _orders.insert(0, order);
    }
    try {
      if (oldOrderId != order.orderId) {
        await _store.deleteOrder(oldOrderId);
      }
      await _store.saveOrder(order);
    } catch (error) {
      debugPrint('AppController.replacePlacedOrder failed: $error');
    }
    notifyListeners();
  }

  void _persistOrder(OrderRecord order) {
    _store.saveOrder(order).catchError((Object error) {
      debugPrint('AppController._persistOrder failed: $error');
    });
    _store.writeSeed('order_seed', _orderSeed);
    _store.writeSeed('ticket_seed', _ticketSeed);
  }

  /// Short printable prefix for a branch (stable across renames of display name).
  String branchTicketPrefix(String branchId) =>
      TicketSequenceService.branchTicketPrefix(branchId);

  /// Next token that will be issued for [branchId] today (Pakistan date).
  int peekNextTicketSequence([String? branchId]) {
    return _ticketSequence.peek(branchId ?? _currentBranchId);
  }

  /// Allocates [count] consecutive token numbers for one branch.
  ///
  /// Client PCs ask the LAN server so every till shares one sequence.
  /// The server / standalone till allocates locally. Numbers reset to 1
  /// when the Pakistan calendar date changes.
  Future<List<AllocatedTicketNumber>> allocateBranchTicketNumbers({
    required String branchId,
    required int count,
  }) async {
    if (count <= 0) {
      return const <AllocatedTicketNumber>[];
    }
    final String? hub = ApiConfig.lanHubUrl;
    if (hub != null && hub.isNotEmpty) {
      try {
        return await _lanHub.allocateTickets(
          branchId: branchId,
          count: count,
        );
      } catch (error) {
        debugPrint(
          'allocateBranchTicketNumbers: LAN unavailable, using local sequence: $error',
        );
      }
    }
    // Hive scan only on the offline fallback (hub numbers may be ahead of us).
    final int minNext = hub != null && hub.isNotEmpty
        ? _store.maxTicketSequenceForDate(branchId: branchId) + 1
        : 1;
    return _ticketSequence.allocate(
      branchId: branchId,
      count: count,
      minNext: minNext,
    );
  }

  Future<void> _hydrateTicketSequence() async {
    final Set<String> branchIds = <String>{_currentBranchId};
    for (final OrderRecord order in _orders) {
      if (order.branchId.isNotEmpty) branchIds.add(order.branchId);
      for (final TicketRecord ticket in order.tickets) {
        if (ticket.branchId.isNotEmpty) branchIds.add(ticket.branchId);
      }
    }
    for (final BookingRecord booking in _bookings) {
      for (final TicketRecord ticket in booking.tickets) {
        if (ticket.branchId.isNotEmpty) branchIds.add(ticket.branchId);
      }
    }
    for (final String branchId in branchIds) {
      final int issued = _store.maxTicketSequenceForDate(branchId: branchId);
      if (issued < 1) continue;
      await _ticketSequence.ensureAtLeast(
        branchId: branchId,
        nextSequence: issued + 1,
      );
    }
  }

  // --- Closing session ----------------------------------------------------
  /// Saves a closing. Pass [notify] false while a dialog is open so the app
  /// shell is not rebuilt underneath the dialog route.
  ClosingSession recordClosing({
    required List<DenominationCount> counts,
    required String notes,
    List<OtherAmount> otherAmounts = const <OtherAmount>[],
    bool notify = true,
  }) {
    final DateTime now = DateTime.now();
    final DateTime start = _sessionOpenedAt ?? now;

    double saleAmount = 0.0;
    final String? uid = _currentUser?.id;
    for (final OrderRecord o in _orders) {
      if (uid != null && uid.isNotEmpty && o.userId != uid) continue;
      // Inclusive shift window so every order in this login counts.
      if (!o.createdAt.isBefore(start) && !o.createdAt.isAfter(now)) {
        saleAmount += o.total;
      }
    }
    for (final BookingRecord b in _bookings) {
      if (!b.createdAt.isBefore(start) && !b.createdAt.isAfter(now)) {
        saleAmount += b.finalAmount;
      }
    }

    final ClosingSession session = ClosingSession(
      id: 'CL-$_closingSeed',
      userId: _currentUser?.id ?? 'u-guest',
      userName: operatorName,
      branchId: _currentBranchId,
      openedAt: start,
      closedAt: now,
      counts: counts,
      otherAmounts: otherAmounts.where((OtherAmount a) => a.amount > 0).toList(),
      notes: notes,
      saleAmount: saleAmount,
    );
    _closings.insert(0, session);
    _closingSeed++;
    _store.saveClosing(session).catchError((Object error) {
      debugPrint('AppController.recordClosing persist failed: $error');
    });
    _store.writeSeed('closing_seed', _closingSeed);
    _enqueueSync(
      SyncEntityType.closing,
      session.id,
      EntitySerializers.closingToJson(session),
    );
    if (notify) {
      notifyListeners();
    }
    return session;
  }

  void deleteClosing(String closingId) {
    final String? uid = _currentUser?.id;
    final int index =
        _closings.indexWhere((ClosingSession s) => s.id == closingId);
    if (index < 0) return;
    if (uid != null &&
        uid.isNotEmpty &&
        _closings[index].userId != uid) {
      return;
    }
    _closings.removeAt(index);
    _store.deleteClosing(closingId);
    notifyListeners();
  }

  // --- Legacy: rides ------------------------------------------------------
  void updateRideStatus(String rideId, RideStatus status) {
    final int index = _rides.indexWhere((RideInfo ride) => ride.id == rideId);
    if (index < 0) return;
    _rides[index] = _rides[index].copyWith(status: status);
    _store.saveRide(_rides[index]);
    _enqueueSync(
      SyncEntityType.ride,
      _rides[index].id,
      EntitySerializers.rideToJson(_rides[index]),
    );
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
    final RideInfo ride = RideInfo(
      id: 'ride-${_rideSeed++}',
      name: name.trim(),
      category: category.trim(),
      price: price,
      capacity: capacity,
      durationMinutes: durationMinutes,
      status: status,
      accent: accents[_rides.length % accents.length],
    );
    _rides.insert(0, ride);
    _store.saveRide(ride);
    _store.writeSeed('ride_seed', _rideSeed);
    _enqueueSync(
      SyncEntityType.ride,
      ride.id,
      EntitySerializers.rideToJson(ride),
    );
    notifyListeners();
  }

  // --- Legacy: bookings ---------------------------------------------------
  Future<BookingRecord> createBooking(BookingDraft draft) async {
    final RideInfo ride =
        _rides.firstWhere((RideInfo item) => item.id == draft.rideId);
    final int ticketCount =
        draft.adultCount + draft.childCount + draft.vipCount;
    final List<AllocatedTicketNumber> allocated =
        await allocateBranchTicketNumbers(
      branchId: _currentBranchId,
      count: ticketCount,
    );
    final BookingRecord booking = _bookingService.createBooking(
      draft: draft,
      ride: ride,
      bookingSeed: _bookingSeed,
      transactionSeed: _transactionSeed,
      branchId: _currentBranchId,
      allocatedTickets: allocated,
    );

    _bookings.insert(0, booking);
    _bookingSeed++;
    _transactionSeed++;
    _persistBooking(booking);
    notifyListeners();
    return booking;
  }

  Future<BookingRecord> createParkTicketBooking({
    required ParkTicketPackage package,
    required String customerName,
    required int adultCount,
    required int childCount,
    required int vipCount,
    required DateTime date,
    required String timeSlot,
    required PaymentMethod paymentMethod,
    required String couponCode,
  }) async {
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

    final int ticketCount = adultCount + childCount + vipCount;
    final List<AllocatedTicketNumber> allocated =
        await allocateBranchTicketNumbers(
      branchId: _currentBranchId,
      count: ticketCount,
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
      branchId: _currentBranchId,
      allocatedTickets: allocated,
    );

    _bookings.insert(0, booking);
    _bookingSeed++;
    _transactionSeed++;
    _persistBooking(booking);
    notifyListeners();
    return booking;
  }

  void _persistBooking(BookingRecord booking) {
    _store.saveBooking(booking).catchError((Object error) {
      debugPrint('AppController._persistBooking failed: $error');
    });
    _store.writeSeed('booking_seed', _bookingSeed);
    _store.writeSeed('transaction_seed', _transactionSeed);
    _store.writeSeed('ticket_seed', _ticketSeed);
    _enqueueSync(
      SyncEntityType.booking,
      booking.bookingId,
      EntitySerializers.bookingToJson(booking),
    );
  }

  VerificationResult verifyTicket(String ticketId) {
    final VerificationOutcome outcome = _verificationService.verify(
      bookings: _bookings,
      ticketId: ticketId,
    );
    if (outcome.bookingIndex != null && outcome.updatedBooking != null) {
      _bookings[outcome.bookingIndex!] = outcome.updatedBooking!;
      _store.saveBooking(outcome.updatedBooking!);
      _enqueueSync(
        SyncEntityType.ticketVerify,
        ticketId,
        EntitySerializers.bookingToJson(outcome.updatedBooking!),
      );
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

    final ReportEntry report = ReportEntry(
      id: 'RP-${_reportSeed++}',
      title: title.trim(),
      type: type,
      periodLabel: periodLabel.trim(),
      totalAmount: amount,
      totalTickets: tickets,
      createdAt: DateTime.now(),
      notes: notes.trim(),
    );
    _reports.insert(0, report);
    _store.saveReport(report);
    _store.writeSeed('report_seed', _reportSeed);
    _enqueueSync(
      SyncEntityType.report,
      report.id,
      EntitySerializers.reportToJson(report),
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
    final ReportEntry updated = ReportEntry(
      id: old.id,
      title: (title ?? old.title).trim(),
      type: type ?? old.type,
      periodLabel: (periodLabel ?? old.periodLabel).trim(),
      totalAmount: old.totalAmount,
      totalTickets: old.totalTickets,
      createdAt: old.createdAt,
      notes: (notes ?? old.notes).trim(),
    );
    _reports[index] = updated;
    _store.saveReport(updated);
    notifyListeners();
  }

  void deleteReport(String reportId) {
    _reports.removeWhere((ReportEntry r) => r.id == reportId);
    _store.deleteReport(reportId);
    notifyListeners();
  }

  /// Merge a record received from a LAN client into this server's live state.
  Future<void> ingestFromLan(
    String kind,
    String entityId,
    Map<String, dynamic> payload,
  ) async {
    try {
      switch (kind) {
        case 'order':
          final OrderRecord order = EntitySerializers.orderFromJson(payload);
          final int index = _orders.indexWhere(
            (OrderRecord o) => o.orderId == order.orderId,
          );
          if (index >= 0) {
            _orders[index] = order;
          } else {
            _orders.insert(0, order);
          }
          _orders.sort(
            (OrderRecord a, OrderRecord b) => b.createdAt.compareTo(a.createdAt),
          );
          break;
        case 'booking':
        case 'ticketVerify':
          final BookingRecord booking =
              EntitySerializers.bookingFromJson(payload);
          final int index = _bookings.indexWhere(
            (BookingRecord b) => b.bookingId == booking.bookingId,
          );
          if (index >= 0) {
            _bookings[index] = booking;
          } else {
            _bookings.insert(0, booking);
          }
          _bookings.sort(
            (BookingRecord a, BookingRecord b) =>
                b.createdAt.compareTo(a.createdAt),
          );
          break;
        case 'closing':
          final ClosingSession session =
              EntitySerializers.closingFromJson(payload);
          final int index = _closings.indexWhere(
            (ClosingSession s) => s.id == session.id,
          );
          if (index >= 0) {
            _closings[index] = session;
          } else {
            _closings.insert(0, session);
          }
          _closings.sort(
            (ClosingSession a, ClosingSession b) =>
                b.closedAt.compareTo(a.closedAt),
          );
          break;
        case 'ride':
          final RideInfo ride = EntitySerializers.rideFromJson(payload);
          final int index = _rides.indexWhere((RideInfo r) => r.id == ride.id);
          if (index >= 0) {
            _rides[index] = ride;
          } else {
            _rides.insert(0, ride);
          }
          break;
        case 'report':
          final ReportEntry report = EntitySerializers.reportFromJson(payload);
          final int index =
              _reports.indexWhere((ReportEntry r) => r.id == report.id);
          if (index >= 0) {
            _reports[index] = report;
          } else {
            _reports.insert(0, report);
          }
          break;
        case 'foodOrder':
          break;
        default:
          debugPrint('AppController.ingestFromLan ignored kind=$kind id=$entityId');
          return;
      }
      notifyListeners();
      _syncService?.syncPending();
    } catch (error) {
      debugPrint('AppController.ingestFromLan failed ($kind $entityId): $error');
    }
  }

  void _enqueueSync(
    SyncEntityType type,
    String entityId,
    Map<String, dynamic> payload,
  ) {
    final SyncService? sync = _syncService;
    if (sync == null) return;
    sync
        .enqueue(
          entityType: type,
          entityId: entityId,
          payload: payload,
        )
        .catchError((Object error) {
      debugPrint('AppController._enqueueSync failed: $error');
      return SyncEnvelope(
        id: 'err',
        entityType: type,
        entityId: entityId,
        payload: payload,
        createdAt: DateTime.now(),
        status: SyncStatus.syncFailed,
        error: error.toString(),
      );
    }    );
  }
}
