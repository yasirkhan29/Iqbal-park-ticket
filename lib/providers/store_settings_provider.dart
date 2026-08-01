import 'package:flutter/material.dart';

import '../core/services/hive_local_store.dart';
import '../core/services/store_settings_service.dart';
import '../models/store_settings.dart';

class StoreSettingsProvider extends ChangeNotifier {
  StoreSettingsProvider({
    StoreSettingsService? service,
    required HiveLocalStore store,
  })  : _service = service ?? StoreSettingsService(),
        _store = store;

  final StoreSettingsService _service;
  final HiveLocalStore _store;

  StoreSettings? _settings;
  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _servedFromCache = false;
  String? _error;

  StoreSettings get settingsOrFallback =>
      _settings ?? _store.loadSettings() ?? StoreSettings.fallback();
  StoreSettings? get settings => _settings;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  bool get servedFromCache => _servedFromCache;
  String? get error => _error;

  Future<void> load({bool force = false}) async {
    if (_isLoading) return;
    if (_hasLoaded && !force) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    final StoreSettings? cached = _store.loadSettings();
    if (cached != null) {
      _settings = cached;
      _servedFromCache = true;
      _hasLoaded = true;
      notifyListeners();
    }

    try {
      // Always hit cloud POS: {posBaseUrl}/mobile/settinginfo
      _settings = await _service.fetchSettings();
      await _store.saveSettings(_settings!);
      _servedFromCache = false;
      _hasLoaded = true;
      _error = null;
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
