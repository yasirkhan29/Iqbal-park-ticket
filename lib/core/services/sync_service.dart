import 'package:flutter/foundation.dart';

import '../../models/sync_envelope.dart';
import 'food_order_api_service.dart';
import 'hive_local_store.dart';
import 'lan_connectivity_service.dart';

/// Pushes pending Hive outbox rows to the server when LAN is back.
///
/// Flow:
/// LAN Available → Client → Server → Database
/// LAN Down      → Client → Hive (+ outbox)
/// LAN Back      → Hive outbox → Server Sync
class SyncService extends ChangeNotifier {
  SyncService({
    required HiveLocalStore store,
    required LanConnectivityService connectivity,
    FoodOrderApiService? foodApi,
  })  : _store = store,
        _connectivity = connectivity,
        _foodApi = foodApi ?? FoodOrderApiService() {
    _connectivity.addListener(_onConnectivityChanged);
  }

  final HiveLocalStore _store;
  final LanConnectivityService _connectivity;
  final FoodOrderApiService _foodApi;

  bool _syncing = false;
  String? _lastSyncError;
  DateTime? _lastSyncAt;

  bool get isSyncing => _syncing;
  bool get lanAvailable => _connectivity.lanAvailable;
  int get pendingCount => _store.pendingSyncCount;
  String? get lastSyncError => _lastSyncError;
  DateTime? get lastSyncAt => _lastSyncAt;

  void _onConnectivityChanged() {
    notifyListeners();
    if (_connectivity.lanAvailable) {
      syncPending();
    }
  }

  /// Enqueue a write for later server push. Always safe offline.
  Future<SyncEnvelope> enqueue({
    required SyncEntityType entityType,
    required String entityId,
    required Map<String, dynamic> payload,
  }) async {
    final SyncEnvelope envelope = await _store.enqueue(
      entityType: entityType,
      entityId: entityId,
      payload: payload,
    );
    notifyListeners();
    if (_connectivity.lanAvailable) {
      // Fire-and-forget; failures stay pending.
      syncPending();
    }
    return envelope;
  }

  /// Flush outbox in createdAt order. Stops on network failure.
  Future<int> syncPending() async {
    if (_syncing) return 0;
    if (!_connectivity.lanAvailable) {
      final bool online = await _connectivity.checkNow();
      if (!online) return 0;
    }

    _syncing = true;
    _lastSyncError = null;
    notifyListeners();

    int synced = 0;
    try {
      final List<SyncEnvelope> pending = _store.loadOutbox(pendingOnly: true);
      for (final SyncEnvelope envelope in pending) {
        try {
          await _push(envelope);
          await _store.updateEnvelope(
            envelope.copyWith(status: SyncStatus.synchronized, error: null),
          );
          // Keep synchronized rows briefly then drop to avoid unbounded growth.
          await _store.removeEnvelope(envelope.id);
          synced++;
          notifyListeners();
        } on _NetworkSyncException catch (error) {
          await _store.updateEnvelope(
            envelope.copyWith(
              status: SyncStatus.pushFailed,
              error: error.message,
              attempts: envelope.attempts + 1,
            ),
          );
          _lastSyncError = error.message;
          break;
        } catch (error) {
          await _store.updateEnvelope(
            envelope.copyWith(
              status: SyncStatus.syncFailed,
              error: error.toString(),
              attempts: envelope.attempts + 1,
            ),
          );
          _lastSyncError = error.toString();
          debugPrint('SyncService push failed for ${envelope.id}: $error');
          // Continue next item for validation errors.
        }
      }
      _lastSyncAt = DateTime.now();
    } finally {
      _syncing = false;
      notifyListeners();
    }
    return synced;
  }

  Future<void> _push(SyncEnvelope envelope) async {
    switch (envelope.entityType) {
      case SyncEntityType.foodOrder:
        await _foodApi.saveOrder(envelope.payload);
        return;
      case SyncEntityType.closing:
        await _foodApi.saveCashClosing(envelope.payload);
        return;
      case SyncEntityType.order:
      case SyncEntityType.booking:
      case SyncEntityType.ride:
      case SyncEntityType.report:
      case SyncEntityType.ticketVerify:
        // Local-only entities for now: mark synced when LAN is up so the
        // outbox drains. Wire to a real LAN sync API when the server exposes one.
        if (!_connectivity.lanAvailable) {
          throw const _NetworkSyncException('LAN unavailable');
        }
        return;
    }
  }

  @override
  void dispose() {
    _connectivity.removeListener(_onConnectivityChanged);
    super.dispose();
  }
}

class _NetworkSyncException implements Exception {
  const _NetworkSyncException(this.message);
  final String message;

  @override
  String toString() => message;
}
