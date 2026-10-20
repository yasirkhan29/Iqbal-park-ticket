import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';

import '../../models/booking_record.dart';
import '../../models/branch.dart';
import '../../models/closing_session.dart';
import '../../models/food_menu_item.dart';
import '../../models/item.dart';
import '../../models/order_record.dart';
import '../../models/remote_user.dart';
import '../../models/report_entry.dart';
import '../../models/ride_info.dart';
import '../../models/store_settings.dart';
import '../../models/sync_envelope.dart';
import '../../models/ticket_record.dart';
import '../local/entity_serializers.dart';
import '../local/hive_boxes.dart';
import '../local/hive_database.dart';
import '../utils/pakistan_time.dart';
import 'ticket_sequence_service.dart';

/// Local source of truth. All writes go here first; sync pushes later.
class HiveLocalStore implements TicketSeedStore {
  HiveLocalStore({Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final Uuid _uuid;

  Box<dynamic> get _orders => HiveDatabase.box(HiveBoxes.orders);
  Box<dynamic> get _bookings => HiveDatabase.box(HiveBoxes.bookings);
  Box<dynamic> get _rides => HiveDatabase.box(HiveBoxes.rides);
  Box<dynamic> get _closings => HiveDatabase.box(HiveBoxes.closings);
  Box<dynamic> get _reports => HiveDatabase.box(HiveBoxes.reports);
  Box<dynamic> get _foodMenu => HiveDatabase.box(HiveBoxes.foodMenu);
  Box<dynamic> get _users => HiveDatabase.box(HiveBoxes.users);
  Box<dynamic> get _settings => HiveDatabase.box(HiveBoxes.settings);
  Box<dynamic> get _outbox => HiveDatabase.box(HiveBoxes.syncOutbox);
  Box<dynamic> get _meta => HiveDatabase.box(HiveBoxes.meta);
  Box<dynamic> get _branches => HiveDatabase.box(HiveBoxes.branches);
  Box<dynamic> get _items => HiveDatabase.box(HiveBoxes.items);

  // --- Branches -----------------------------------------------------------

  List<Branch> loadBranches() {
    final List<Branch> result = <Branch>[];
    for (final dynamic value in _branches.values) {
      if (value is! Map) continue;
      try {
        result.add(Branch.fromJson(Map<String, dynamic>.from(value)));
      } catch (error) {
        debugPrint('HiveLocalStore.loadBranches skip: $error');
      }
    }
    result.sort(
      (Branch a, Branch b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return result;
  }

  Future<void> saveBranch(Branch branch) async {
    await _branches.put(branch.id, branch.toJson());
  }

  Future<void> deleteBranch(String branchId) async {
    await _branches.delete(branchId);
  }

  // --- Catalog items ------------------------------------------------------

  List<Item> loadItems() {
    final List<Item> result = <Item>[];
    for (final dynamic value in _items.values) {
      if (value is! Map) continue;
      try {
        result.add(
          EntitySerializers.itemFromJson(Map<String, dynamic>.from(value)),
        );
      } catch (error) {
        debugPrint('HiveLocalStore.loadItems skip: $error');
      }
    }
    return result;
  }

  Future<void> saveItem(Item item) async {
    await _items.put(item.id, EntitySerializers.itemToJson(item));
  }

  Future<void> saveItems(List<Item> items) async {
    await _items.clear();
    for (final Item item in items) {
      await _items.put(item.id, EntitySerializers.itemToJson(item));
    }
  }

  Future<void> deleteItem(String itemId) async {
    await _items.delete(itemId);
  }

  // --- Orders -------------------------------------------------------------

  List<OrderRecord> loadOrders() {
    final List<OrderRecord> result = <OrderRecord>[];
    for (final dynamic value in _orders.values) {
      if (value is! Map) continue;
      try {
        result.add(
          EntitySerializers.orderFromJson(Map<String, dynamic>.from(value)),
        );
      } catch (error) {
        debugPrint('HiveLocalStore.loadOrders skip: $error');
      }
    }
    result.sort(
      (OrderRecord a, OrderRecord b) => b.createdAt.compareTo(a.createdAt),
    );
    return result;
  }

  Future<void> saveOrder(OrderRecord order) async {
    await _orders.put(order.orderId, EntitySerializers.orderToJson(order));
  }

  Future<void> saveOrders(List<OrderRecord> orders) async {
    await _orders.clear();
    for (final OrderRecord order in orders) {
      await _orders.put(order.orderId, EntitySerializers.orderToJson(order));
    }
  }

  Future<void> deleteOrder(String orderId) async {
    await _orders.delete(orderId);
  }

  // --- Bookings -----------------------------------------------------------

  List<BookingRecord> loadBookings() {
    final List<BookingRecord> result = <BookingRecord>[];
    for (final dynamic value in _bookings.values) {
      if (value is! Map) continue;
      try {
        result.add(
          EntitySerializers.bookingFromJson(Map<String, dynamic>.from(value)),
        );
      } catch (error) {
        debugPrint('HiveLocalStore.loadBookings skip: $error');
      }
    }
    result.sort(
      (BookingRecord a, BookingRecord b) => b.createdAt.compareTo(a.createdAt),
    );
    return result;
  }

  Future<void> saveBooking(BookingRecord booking) async {
    await _bookings.put(
      booking.bookingId,
      EntitySerializers.bookingToJson(booking),
    );
  }

  Future<void> deleteBooking(String bookingId) async {
    await _bookings.delete(bookingId);
  }

  // --- Rides --------------------------------------------------------------

  List<RideInfo> loadRides() {
    final List<RideInfo> result = <RideInfo>[];
    for (final dynamic value in _rides.values) {
      if (value is! Map) continue;
      try {
        result.add(
          EntitySerializers.rideFromJson(Map<String, dynamic>.from(value)),
        );
      } catch (error) {
        debugPrint('HiveLocalStore.loadRides skip: $error');
      }
    }
    return result;
  }

  Future<void> saveRide(RideInfo ride) async {
    await _rides.put(ride.id, EntitySerializers.rideToJson(ride));
  }

  Future<void> saveRides(List<RideInfo> rides) async {
    await _rides.clear();
    for (final RideInfo ride in rides) {
      await _rides.put(ride.id, EntitySerializers.rideToJson(ride));
    }
  }

  // --- Closings -----------------------------------------------------------

  List<ClosingSession> loadClosings() {
    final List<ClosingSession> result = <ClosingSession>[];
    for (final dynamic value in _closings.values) {
      if (value is! Map) continue;
      try {
        result.add(
          EntitySerializers.closingFromJson(Map<String, dynamic>.from(value)),
        );
      } catch (error) {
        debugPrint('HiveLocalStore.loadClosings skip: $error');
      }
    }
    result.sort(
      (ClosingSession a, ClosingSession b) =>
          b.closedAt.compareTo(a.closedAt),
    );
    return result;
  }

  Future<void> saveClosing(ClosingSession session) async {
    await _closings.put(session.id, EntitySerializers.closingToJson(session));
  }

  Future<void> deleteClosing(String closingId) async {
    await _closings.delete(closingId);
  }

  // --- Reports ------------------------------------------------------------

  List<ReportEntry> loadReports() {
    final List<ReportEntry> result = <ReportEntry>[];
    for (final dynamic value in _reports.values) {
      if (value is! Map) continue;
      try {
        result.add(
          EntitySerializers.reportFromJson(Map<String, dynamic>.from(value)),
        );
      } catch (error) {
        debugPrint('HiveLocalStore.loadReports skip: $error');
      }
    }
    result.sort(
      (ReportEntry a, ReportEntry b) => b.createdAt.compareTo(a.createdAt),
    );
    return result;
  }

  Future<void> saveReport(ReportEntry report) async {
    await _reports.put(report.id, EntitySerializers.reportToJson(report));
  }

  Future<void> deleteReport(String reportId) async {
    await _reports.delete(reportId);
  }

  // --- Food menu cache ----------------------------------------------------

  List<FoodMenuItem> loadFoodMenu() {
    final List<FoodMenuItem> result = <FoodMenuItem>[];
    for (final dynamic value in _foodMenu.values) {
      if (value is! Map) continue;
      try {
        result.add(FoodMenuItem.fromJson(Map<String, dynamic>.from(value)));
      } catch (error) {
        debugPrint('HiveLocalStore.loadFoodMenu skip: $error');
      }
    }
    return result;
  }

  Future<void> saveFoodMenu(List<FoodMenuItem> items) async {
    await _foodMenu.clear();
    for (final FoodMenuItem item in items) {
      await _foodMenu.put(item.id, EntitySerializers.foodItemToJson(item));
    }
  }

  // --- Users cache --------------------------------------------------------

  List<RemoteUser> loadUsers() {
    final List<RemoteUser> result = <RemoteUser>[];
    for (final dynamic value in _users.values) {
      if (value is! Map) continue;
      try {
        result.add(RemoteUser.fromJson(Map<String, dynamic>.from(value)));
      } catch (error) {
        debugPrint('HiveLocalStore.loadUsers skip: $error');
      }
    }
    return result;
  }

  Future<void> saveUsers(List<RemoteUser> users) async {
    await _users.clear();
    for (final RemoteUser user in users) {
      await _users.put(user.id, EntitySerializers.remoteUserToJson(user));
    }
  }

  // --- Settings cache -----------------------------------------------------

  StoreSettings? loadSettings() {
    final dynamic raw = _settings.get('current');
    if (raw is! Map) return null;
    try {
      return StoreSettings.fromJson(Map<String, dynamic>.from(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSettings(StoreSettings settings) async {
    await _settings.put(
      'current',
      EntitySerializers.storeSettingsToJson(settings),
    );
  }

  // --- Sync outbox --------------------------------------------------------

  Future<SyncEnvelope> enqueue({
    required SyncEntityType entityType,
    required String entityId,
    required Map<String, dynamic> payload,
    bool syncedLan = false,
    bool syncedCloud = false,
  }) async {
    final SyncEnvelope envelope = SyncEnvelope(
      id: _uuid.v4(),
      entityType: entityType,
      entityId: entityId,
      payload: payload,
      createdAt: DateTime.now().toUtc(),
      status: SyncStatus.pending,
      syncedLan: syncedLan,
      syncedCloud: syncedCloud,
    );
    await _outbox.put(envelope.id, envelope.toJson());
    return envelope;
  }

  /// Drop older pending rows for the same entity, then enqueue (LAN ingest).
  Future<SyncEnvelope> replacePending({
    required SyncEntityType entityType,
    required String entityId,
    required Map<String, dynamic> payload,
    bool syncedLan = false,
    bool syncedCloud = false,
  }) async {
    await removePending(entityType: entityType, entityId: entityId);
    return enqueue(
      entityType: entityType,
      entityId: entityId,
      payload: payload,
      syncedLan: syncedLan,
      syncedCloud: syncedCloud,
    );
  }

  Future<void> removePending({
    required SyncEntityType entityType,
    required String entityId,
  }) async {
    for (final SyncEnvelope existing in loadOutbox(pendingOnly: false)) {
      if (existing.entityType == entityType &&
          existing.entityId == entityId) {
        await _outbox.delete(existing.id);
      }
    }
  }

  bool hasPending({
    required SyncEntityType entityType,
    required String entityId,
  }) {
    return loadOutbox(pendingOnly: true).any(
      (SyncEnvelope e) =>
          e.entityType == entityType && e.entityId == entityId,
    );
  }

  List<SyncEnvelope> loadOutbox({bool pendingOnly = false}) {
    final List<SyncEnvelope> result = <SyncEnvelope>[];
    for (final dynamic value in _outbox.values) {
      if (value is! Map) continue;
      try {
        final SyncEnvelope envelope =
            SyncEnvelope.fromJson(Map<String, dynamic>.from(value));
        if (pendingOnly && !envelope.isPending) continue;
        result.add(envelope);
      } catch (error) {
        debugPrint('HiveLocalStore.loadOutbox skip: $error');
      }
    }
    result.sort(
      (SyncEnvelope a, SyncEnvelope b) => a.createdAt.compareTo(b.createdAt),
    );
    return result;
  }

  int get pendingSyncCount => loadOutbox(pendingOnly: true).length;

  Future<void> updateEnvelope(SyncEnvelope envelope) async {
    await _outbox.put(envelope.id, envelope.toJson());
  }

  Future<void> removeEnvelope(String id) async {
    await _outbox.delete(id);
  }

  // --- Meta / seeds -------------------------------------------------------

  @override
  int readSeed(String key, int fallback) {
    final dynamic value = _meta.get(key);
    return int.tryParse((value ?? fallback).toString()) ?? fallback;
  }

  @override
  Future<void> writeSeed(String key, int value) async {
    await _meta.put(key, value);
    await _meta.flush();
  }

  /// Highest printed token for [branchId] on the Pakistan calendar day.
  int maxTicketSequenceForDate({
    required String branchId,
    int? pakistanDateKey,
  }) {
    final int today = pakistanDateKey ?? PakistanTime.dateKey();
    int maxSeq = 0;
    void consider(TicketRecord ticket) {
      if (ticket.sequenceNo < 1) return;
      final String issuedBranch =
          ticket.branchId.isEmpty ? branchId : ticket.branchId;
      if (issuedBranch != branchId) return;
      if (PakistanTime.dateKey(ticket.date) != today) return;
      if (ticket.sequenceNo > maxSeq) maxSeq = ticket.sequenceNo;
    }

    for (final OrderRecord order in loadOrders()) {
      for (final TicketRecord ticket in order.tickets) {
        consider(ticket);
      }
    }
    for (final BookingRecord booking in loadBookings()) {
      for (final TicketRecord ticket in booking.tickets) {
        consider(ticket);
      }
    }
    return maxSeq;
  }

  bool get ridesSeeded => _meta.get('rides_seeded') == true;

  Future<void> markRidesSeeded() async {
    await _meta.put('rides_seeded', true);
  }

  bool itemsSeededForUser(String userId) =>
      _meta.get('items_seeded_$userId') == true;

  Future<void> markItemsSeededForUser(String userId) async {
    await _meta.put('items_seeded_$userId', true);
  }
}
