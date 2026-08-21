import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';

import '../core/services/hive_local_store.dart';
import '../core/services/user_directory_service.dart';
import '../models/remote_user.dart';

class UserDirectoryProvider extends ChangeNotifier {
  UserDirectoryProvider({
    UserDirectoryService? service,
    required HiveLocalStore store,
  })  : _service = service ?? UserDirectoryService(),
        _store = store;

  final UserDirectoryService _service;
  final HiveLocalStore _store;

  final List<RemoteUser> _users = <RemoteUser>[];
  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _servedFromCache = false;
  String? _error;

  List<RemoteUser> get users => List<RemoteUser>.unmodifiable(_users);
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  bool get servedFromCache => _servedFromCache;
  String? get error => _error;

  Future<void> load({bool force = false}) async {
    if (_isLoading) return;
    if (_hasLoaded && !force && _users.isNotEmpty) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    final List<RemoteUser> cached = _store.loadUsers();
    if (cached.isNotEmpty) {
      _users
        ..clear()
        ..addAll(cached);
      _servedFromCache = true;
      _hasLoaded = true;
      notifyListeners();
    }

    try {
      // Staff list always comes from cloud POS, not the LAN hub.
      final List<RemoteUser> fetched = await _service.fetchUsers();
      _users
        ..clear()
        ..addAll(fetched);
      await _store.saveUsers(fetched);
      _servedFromCache = false;
      debugPrint('UserDirectoryProvider.load fetched ${fetched.length} users.');
      if (fetched.isEmpty) {
        _error = 'API responded successfully but returned 0 users.';
      }
      _hasLoaded = true;
    } catch (error, stackTrace) {
      debugPrint('UserDirectoryProvider.load failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (_users.isEmpty) {
        _error = error.toString();
        _hasLoaded = false;
      } else {
        _error = 'Using cached users (server unreachable).';
        _servedFromCache = true;
        _hasLoaded = true;
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<RemoteUser?> authenticate({
    required String username,
    required String password,
  }) async {
    await load(force: !_hasLoaded || _users.isEmpty);

    final String normalizedUsername = username.trim().toLowerCase();
    // Backend stores MD5(plain password). Hash on client, then compare.
    final String plainPassword = password.trim();
    final String hashedPassword =
        md5.convert(utf8.encode(plainPassword)).toString().toLowerCase();
    final bool looksHashed =
        RegExp(r'^[a-f0-9]{32}$').hasMatch(plainPassword.toLowerCase());

    try {
      final RemoteUser match = _users.firstWhere(
        (RemoteUser user) =>
            user.username.toLowerCase() == normalizedUsername &&
            (user.passwordHash == hashedPassword ||
                (looksHashed &&
                    user.passwordHash == plainPassword.toLowerCase())),
      );
      debugPrint(
        'UserDirectoryProvider.authenticate success for $normalizedUsername',
      );
      return match;
    } on StateError {
      debugPrint(
        'UserDirectoryProvider.authenticate failed for $normalizedUsername',
      );
      return null;
    }
  }
}
