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

  /// Menu sorted by price (low → high), then title A–Z.
  List<FoodMenuItem> get items {
    final List<FoodMenuItem> sorted = List<FoodMenuItem>.of(_items)
      ..sort((FoodMenuItem a, FoodMenuItem b) {
        final int byPrice = a.price.compareTo(b.price);
        if (byPrice != 0) return byPrice;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });
    return List<FoodMenuItem>.unmodifiable(sorted);
  }
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get hasLoaded => _hasLoaded;
  bool get servedFromCache => _servedFromCache;
  String? get error => _error;

  /// Categories sorted A–Z by name.
  List<ItemCategory> get categories {
    final Map<String, String> names = <String, String>{};
    for (final FoodMenuItem item in _items) {
      names.putIfAbsent(item.categoryId,
          () => item.category.isEmpty ? 'Uncategorized' : item.category);
    }
    final List<MapEntry<String, String>> entries = names.entries.toList()
      ..sort((MapEntry<String, String> a, MapEntry<String, String> b) =>
          a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    return <ItemCategory>[
      for (int i = 0; i < entries.length; i++)
        ItemCategory(
          id: entries[i].key,
          name: entries[i].value,
          accent: _palette[i % _palette.length],
        ),
    ];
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
        // enqueue no longer waits for the push (that slowed every punch);
        // the sale only counts as offline when the server PC is unreachable.
        final bool offline = !_syncService.canReachLanHub;
        return FoodOrderSaveResult(
          remoteOrders: const <RemoteSavedOrder>[],
          synced: !offline,
          queuedOffline: offline,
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
