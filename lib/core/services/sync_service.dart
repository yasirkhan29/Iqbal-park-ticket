import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/sync_envelope.dart';
import '../config/api_config.dart';
import 'food_order_api_service.dart';
import 'hive_local_store.dart';
import 'lan_connectivity_service.dart';
import 'lan_hub_client.dart';
import '../../providers/lan_network_provider.dart';

/// Pushes pending Hive outbox rows to the LAN server PC and/or online POS.
///
/// Each row stays queued until both required destinations succeed:
/// - Client (paired hub): Hive ingest on the server PC
/// - foodOrder / closing: online `save_order` / cash close
///
/// Either link coming back (LAN or internet) auto-flushes what it can.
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
    _retryTimer = Timer.periodic(_retryEvery, (_) {
      if (_store.pendingSyncCount > 0 && _canSyncAnything) {
        syncPending();
      }
    });
  }

  /// Rows that failed (cloud blip, LAN timeout) are retried on this cadence
  /// even when connectivity does not change.
  static const Duration _retryEvery = Duration(seconds: 15);
  Timer? _retryTimer;

  /// Set when [syncPending] is called mid-flush, so new rows are not left
  /// waiting for the next trigger.
  bool _rerunRequested = false;

  final HiveLocalStore _store;
  final LanConnectivityService _connectivity;
  final FoodOrderApiService _foodApi;
  final LanHubClient _lanHub;
  LanNetworkProvider? _lanNetwork;

  bool _syncing = false;
  String? _lastSyncError;
  DateTime? _lastSyncAt;
  int _flushHops = 0;
  int _lastBatchSent = 0;
  int _noticeGeneration = 0;

  bool get isSyncing => _syncing;
  bool get lanAvailable => _connectivity.lanAvailable;
  int get pendingCount => _store.pendingSyncCount;
  String? get lastSyncError => _lastSyncError;
  DateTime? get lastSyncAt => _lastSyncAt;

  /// Successful LAN / online writes in the last finished flush.
  int get lastBatchSent => _lastBatchSent;

  /// Bumps when a flush actually sent data (for snackbar listeners).
  int get noticeGeneration => _noticeGeneration;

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

  /// Paired client that can currently reach the LAN server PC.
  bool get canReachLanHub => _canPushToLan;

  bool get _isClientConnected {
    final LanNetworkProvider? lan = _lanNetwork;
    return lan != null && lan.isClient && lan.isConnected;
  }

  bool get _canPushToCloud => _connectivity.posAvailable;

  bool get _canSyncAnything => _canPushToLan || _canPushToCloud;

  void _onLanNetworkChanged() {
    if (_canSyncAnything) {
      syncPending();
    }
  }

  void _onConnectivityChanged() {
    notifyListeners();
    if (_canSyncAnything) {
      syncPending();
    }
  }

  /// Enqueue a write for later server / cloud push. Always safe offline.
  Future<SyncEnvelope> enqueue({
    required SyncEntityType entityType,
    required String entityId,
    required Map<String, dynamic> payload,
  }) async {
    final SyncEnvelope envelope = await _store.enqueue(
      entityType: entityType,
      entityId: entityId,
      payload: payload,
      syncedLan: !_hasLanHub,
      syncedCloud: !entityType.needsCloud,
    );
    notifyListeners();
    // Do not await: a sale must print without waiting on LAN / internet.
    if (_canSyncAnything) {
      unawaited(syncPending());
    }
    return envelope;
  }

  /// Flush outbox. Each row is sent to LAN and/or online POS independently;
  /// a down link does not block the other.
  Future<int> syncPending() async {
    if (_syncing) {
      _rerunRequested = true;
      return 0;
    }
    if (!_canSyncAnything) {
      return 0;
    }

    _syncing = true;
    _lastSyncError = null;
    _flushHops = 0;
    notifyListeners();

    int synced = 0;
    try {
      while (true) {
        _rerunRequested = false;
        final int batch = await _flushOnce();
        synced += batch;
        if (_store.pendingSyncCount <= 0 || !_canSyncAnything) break;
        if (batch <= 0 && !_rerunRequested) break;
      }
      _lastSyncAt = DateTime.now();
    } finally {
      _syncing = false;
      if (_flushHops > 0) {
        _lastBatchSent = _flushHops;
        _noticeGeneration++;
      }
      notifyListeners();
    }
    return synced;
  }

  Future<int> _flushOnce() async {
    int synced = 0;
    final List<SyncEnvelope> pending = _store.loadOutbox(pendingOnly: true);
    for (final SyncEnvelope envelope in pending) {
      try {
        final ({SyncEnvelope envelope, int hops}) result =
            await _push(envelope);
        _flushHops += result.hops;
        if (result.envelope.isFullySynced) {
          await _store.removeEnvelope(envelope.id);
          synced++;
        } else {
          await _store.updateEnvelope(result.envelope);
        }
        notifyListeners();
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
    return synced;
  }

  Future<({SyncEnvelope envelope, int hops})> _push(SyncEnvelope envelope) async {
    SyncEnvelope current = envelope;
    int hops = 0;

    if (!_hasLanHub && !current.syncedLan) {
      current = current.copyWith(syncedLan: true);
    }
    if (!current.entityType.needsCloud && !current.syncedCloud) {
      current = current.copyWith(syncedCloud: true);
    }
    if (current.isFullySynced) {
      return (
        envelope:
            current.copyWith(status: SyncStatus.synchronized, error: null),
        hops: hops,
      );
    }

    String? lastError;

    if (!current.syncedLan && _canPushToLan) {
      try {
        final Map<String, dynamic> payload =
            Map<String, dynamic>.from(current.payload);
        if (current.syncedCloud) {
          payload['posSynced'] = true;
        }
        await _lanHub.ingest(
          entityType: current.entityType,
          entityId: current.entityId,
          payload: payload,
        );
        hops++;
        // Hub got it without posSynced, so the server PC queues the cloud
        // push itself. Pushing from here too saves the order twice online.
        current = current.copyWith(
          syncedLan: true,
          syncedCloud: true,
          status: SyncStatus.pending,
          error: null,
        );
      } catch (error) {
        lastError = 'LAN ingest failed: $error';
      }
    }

    if (!current.syncedCloud &&
        current.entityType.needsCloud &&
        _canPushToCloud) {
      try {
        final Map<String, dynamic> cloudPayload =
            Map<String, dynamic>.from(current.payload)..remove('posSynced');
        if (current.entityType == SyncEntityType.foodOrder) {
          await _foodApi.saveOrder(cloudPayload);
        } else if (current.entityType == SyncEntityType.closing) {
          await _foodApi.saveCashClosing(cloudPayload);
        }
        hops++;
        current = current.copyWith(
          syncedCloud: true,
          status: SyncStatus.pending,
          error: null,
        );
      } catch (error) {
        lastError = 'Online POS failed: $error';
      }
    }

    if (current.isFullySynced) {
      return (
        envelope:
            current.copyWith(status: SyncStatus.synchronized, error: null),
        hops: hops,
      );
    }

    if (lastError != null) {
      _lastSyncError = lastError;
      return (
        envelope: current.copyWith(
          status: SyncStatus.pushFailed,
          error: lastError,
          attempts: current.attempts + 1,
        ),
        hops: hops,
      );
    }

    return (envelope: current, hops: hops);
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _lanNetwork?.removeListener(_onLanNetworkChanged);
    _connectivity.removeListener(_onConnectivityChanged);
    super.dispose();
  }
}
