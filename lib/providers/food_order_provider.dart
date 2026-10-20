import 'package:flutter/material.dart';

import '../core/config/api_config.dart';
import '../core/services/food_order_api_service.dart';
import '../core/services/hive_local_store.dart';
import '../core/services/lan_connectivity_service.dart';
import '../core/services/sync_service.dart';
import '../models/category.dart';
import '../models/food_menu_item.dart';
import '../models/sync_envelope.dart';

class FoodOrderProvider extends ChangeNotifier {
  FoodOrderProvider({
    FoodOrderApiService? service,
    required HiveLocalStore store,
    required LanConnectivityService connectivity,
    required SyncService syncService,
  })  : _service = service ?? FoodOrderApiService(),
        _store = store,
        _connectivity = connectivity,
        _syncService = syncService;

  final FoodOrderApiService _service;
  final HiveLocalStore _store;
  final LanConnectivityService _connectivity;
  final SyncService _syncService;

  final List<FoodMenuItem> _items = <FoodMenuItem>[];
  bool _isLoading = false;
  bool _isSaving = false;
  bool _hasLoaded = false;
  bool _servedFromCache = false;
  String? _error;

  static const List<Color> _palette = <Color>[
    Color(0xFF45D483),
    Color(0xFF5CD6FF),
    Color(0xFFFFB155),
    Color(0xFFAF7CFF),
    Color(0xFFFF6B6B),
    Color(0xFF86C7E7),
  ];

  List<FoodMenuItem> get items => List<FoodMenuItem>.unmodifiable(_items);
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get hasLoaded => _hasLoaded;
  bool get servedFromCache => _servedFromCache;
  String? get error => _error;

  List<ItemCategory> get categories {
    final Map<String, ItemCategory> result = <String, ItemCategory>{};
    for (final FoodMenuItem item in _items) {
      if (result.containsKey(item.categoryId)) continue;
      result[item.categoryId] = ItemCategory(
        id: item.categoryId,
        name: item.category.isEmpty ? 'Uncategorized' : item.category,
        accent: _palette[result.length % _palette.length],
      );
    }
    return result.values.toList();
  }

  /// POS menu: always fetch from cloud, fall back to Hive cache.
  Future<void> load({bool force = false}) async {
    if (_isLoading) return;
    if (_hasLoaded && !force) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    final List<FoodMenuItem> cached = _store.loadFoodMenu();
    if (cached.isNotEmpty) {
      _items
        ..clear()
        ..addAll(cached);
      _servedFromCache = true;
      _hasLoaded = true;
      notifyListeners();
    }

    try {
      final List<FoodMenuItem> fetched = await _service.fetchFoodItems();
      _items
        ..clear()
        ..addAll(fetched);
      await _store.saveFoodMenu(fetched);
      _servedFromCache = false;
      if (fetched.isEmpty) {
        _error = 'Food API responded successfully but returned 0 items.';
      }
      _hasLoaded = true;
    } catch (error, stackTrace) {
      debugPrint('FoodOrderProvider.load failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (_items.isEmpty) {
        _error = error.toString();
      } else {
        _error = 'Using cached menu (server unreachable).';
        _servedFromCache = true;
      }
      _hasLoaded = true;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Offline-first: LAN hub when paired, otherwise cloud POS, else Hive outbox.
  Future<FoodOrderSaveResult> saveOrder(Map<String, dynamic> payload) async {
    _isSaving = true;
    notifyListeners();
    try {
      final bool useLanHub = ApiConfig.lanHubUrl != null &&
          ApiConfig.lanHubUrl!.isNotEmpty;

      if (useLanHub) {
        String entityId = DateTime.now().microsecondsSinceEpoch.toString();
        final Object? orders = payload['orders'];
        if (orders is List && orders.isNotEmpty && orders.first is Map) {
          entityId = ((orders.first as Map)['marge_order_id'] ?? entityId)
              .toString();
        }
        await _syncService.enqueue(
          entityType: SyncEntityType.foodOrder,
          entityId: entityId,
          payload: payload,
        );
        final bool stillQueued = _store.hasPending(
          entityType: SyncEntityType.foodOrder,
          entityId: entityId,
        );
        return FoodOrderSaveResult(
          remoteOrders: const <RemoteSavedOrder>[],
          synced: !stillQueued,
          queuedOffline: stillQueued,
          localOrderId: entityId,
        );
      }

      final bool cloudUp = _connectivity.posAvailable;

      if (cloudUp) {
        try {
          final List<RemoteSavedOrder> saved =
              await _service.saveOrder(payload);
          return FoodOrderSaveResult(
            remoteOrders: saved,
            synced: true,
            queuedOffline: false,
          );
        } catch (error) {
          debugPrint(
            'FoodOrderProvider.saveOrder online failed, queueing: $error',
          );
        }
      }

      String entityId = DateTime.now().microsecondsSinceEpoch.toString();
      final Object? orders = payload['orders'];
      if (orders is List && orders.isNotEmpty && orders.first is Map) {
        entityId = ((orders.first as Map)['marge_order_id'] ?? entityId)
            .toString();
      }

      await _syncService.enqueue(
        entityType: SyncEntityType.foodOrder,
        entityId: entityId,
        payload: payload,
      );

      return FoodOrderSaveResult(
        remoteOrders: const <RemoteSavedOrder>[],
        synced: false,
        queuedOffline: true,
        localOrderId: entityId,
      );
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}

class FoodOrderSaveResult {
  const FoodOrderSaveResult({
    required this.remoteOrders,
    required this.synced,
    required this.queuedOffline,
    this.localOrderId,
  });

  final List<RemoteSavedOrder> remoteOrders;
  final bool synced;
  final bool queuedOffline;
  final String? localOrderId;
}
