import 'package:flutter/foundation.dart';

import '../../models/sync_envelope.dart';
import '../config/api_config.dart';
import 'food_order_api_service.dart';
import 'hive_local_store.dart';
import 'lan_connectivity_service.dart';
import 'lan_hub_client.dart';
import '../../providers/lan_network_provider.dart';

/// Pushes pending Hive outbox rows.
///
/// Client (paired to LAN hub):
///   outbox → POST /parkpass/ingest on the server PC
/// Server (hosting, no hub URL):
///   outbox foodOrder/closing → online POS when internet is up
class SyncService extends ChangeNotifier {
  SyncService({
    required HiveLocalStore store,
    required LanConnectivityService connectivity,
    FoodOrderApiService? foodApi,
    LanHubClient? lanHub,
  })  : _store = store,
        _connectivity = connectivity,
        _foodApi = foodApi ?? FoodOrderApiService(),
        _lanHub = lanHub ?? LanHubClient() {
    _connectivity.addListener(_onConnectivityChanged);
  }

  final HiveLocalStore _store;
  final LanConnectivityService _connectivity;
  final FoodOrderApiService _foodApi;
  final LanHubClient _lanHub;
  LanNetworkProvider? _lanNetwork;

  bool _syncing = false;
  String? _lastSyncError;
  DateTime? _lastSyncAt;

  bool get isSyncing => _syncing;
  bool get lanAvailable => _connectivity.lanAvailable;
  int get pendingCount => _store.pendingSyncCount;
  String? get lastSyncError => _lastSyncError;
  DateTime? get lastSyncAt => _lastSyncAt;

  void attachLanNetwork(LanNetworkProvider lan) {
    _lanNetwork?.removeListener(_onLanNetworkChanged);
    _lanNetwork = lan;
    lan.addListener(_onLanNetworkChanged);
  }

  bool get _hasLanHub {
    final String? hub = ApiConfig.lanHubUrl;
    return hub != null && hub.isNotEmpty;
  }

  bool get _canPushToLan =>
      _hasLanHub && (_connectivity.lanAvailable || _isClientConnected);

  bool get _isClientConnected {
    final LanNetworkProvider? lan = _lanNetwork;
    return lan != null && lan.isClient && lan.isConnected;
  }

  bool get _canPushToCloud =>
      !_hasLanHub && _connectivity.posAvailable;

  void _onLanNetworkChanged() {
    if (_canPushToLan || _canPushToCloud) {
      syncPending();
    }
  }

  void _onConnectivityChanged() {
    notifyListeners();
    if (_canPushToLan || _canPushToCloud) {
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
    if (_canPushToLan || _canPushToCloud) {
      syncPending();
    }
    return envelope;
  }

  /// Flush outbox in createdAt order. Stops on network failure.
  Future<int> syncPending() async {
    if (_syncing) return 0;
    if (!_canPushToLan && !_canPushToCloud) {
      return 0;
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
        }
      }
      _lastSyncAt = DateTime.now();
    } finally {
      _syncing = false;
      notifyListeners();
    }
    if (synced > 0 &&
        _store.pendingSyncCount > 0 &&
        (_canPushToLan || _canPushToCloud)) {
      return synced + await syncPending();
    }
    return synced;
  }

  Future<void> _push(SyncEnvelope envelope) async {
    if (_hasLanHub) {
      if (!_canPushToLan) {
        throw const _NetworkSyncException('LAN server unreachable');
      }
      try {
        await _lanHub.ingest(
          entityType: envelope.entityType,
          entityId: envelope.entityId,
          payload: envelope.payload,
        );
      } catch (error) {
        throw _NetworkSyncException('LAN ingest failed: $error');
      }
      return;
    }

    switch (envelope.entityType) {
      case SyncEntityType.foodOrder:
        if (!_connectivity.posAvailable) {
          throw const _NetworkSyncException('Online POS unreachable');
        }
        await _foodApi.saveOrder(envelope.payload);
        return;
      case SyncEntityType.closing:
        if (!_connectivity.posAvailable) {
          throw const _NetworkSyncException('Online POS unreachable');
        }
        await _foodApi.saveCashClosing(envelope.payload);
        return;
      case SyncEntityType.order:
      case SyncEntityType.booking:
      case SyncEntityType.ride:
      case SyncEntityType.report:
      case SyncEntityType.ticketVerify:
        return;
    }
  }

  @override
  void dispose() {
    _lanNetwork?.removeListener(_onLanNetworkChanged);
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
