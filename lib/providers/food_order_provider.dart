import 'package:flutter/material.dart';

import '../core/services/food_order_api_service.dart';
import '../models/category.dart';
import '../models/food_menu_item.dart';

class FoodOrderProvider extends ChangeNotifier {
  FoodOrderProvider({FoodOrderApiService? service})
      : _service = service ?? FoodOrderApiService();

  final FoodOrderApiService _service;

  final List<FoodMenuItem> _items = <FoodMenuItem>[];
  bool _isLoading = false;
  bool _isSaving = false;
  bool _hasLoaded = false;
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

  Future<void> load({bool force = false}) async {
    if (_isLoading) return;
    if (_hasLoaded && !force) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final List<FoodMenuItem> fetched = await _service.fetchFoodItems();
      _items
        ..clear()
        ..addAll(fetched);
      if (fetched.isEmpty) {
        _error = 'Food API responded successfully but returned 0 items.';
      }
      _hasLoaded = true;
    } catch (error, stackTrace) {
      debugPrint('FoodOrderProvider.load failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      _error = error.toString();
      _hasLoaded = true;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<List<RemoteSavedOrder>> saveOrder(Map<String, dynamic> payload) async {
    _isSaving = true;
    notifyListeners();
    try {
      return await _service.saveOrder(payload);
    } catch (error, stackTrace) {
      debugPrint('FoodOrderProvider.saveOrder failed: $error');
      debugPrint('Save order payload: $payload');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}
