import 'package:flutter/material.dart';

import '../core/services/store_settings_service.dart';
import '../models/store_settings.dart';

class StoreSettingsProvider extends ChangeNotifier {
  StoreSettingsProvider({StoreSettingsService? service})
      : _service = service ?? StoreSettingsService();

  final StoreSettingsService _service;

  StoreSettings? _settings;
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _error;

  StoreSettings get settingsOrFallback => _settings ?? StoreSettings.fallback();
  StoreSettings? get settings => _settings;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  String? get error => _error;

  Future<void> load({bool force = false}) async {
    if (_isLoading) return;
    if (_hasLoaded && !force) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _settings = await _service.fetchSettings();
      _hasLoaded = true;
    } catch (error, stackTrace) {
      debugPrint('StoreSettingsProvider.load failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      _error = error.toString();
      _hasLoaded = true;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
