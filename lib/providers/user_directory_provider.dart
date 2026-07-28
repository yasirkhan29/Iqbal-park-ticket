import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';

import '../core/services/user_directory_service.dart';
import '../models/remote_user.dart';

class UserDirectoryProvider extends ChangeNotifier {
  UserDirectoryProvider({UserDirectoryService? service})
      : _service = service ?? UserDirectoryService();

  final UserDirectoryService _service;

  final List<RemoteUser> _users = <RemoteUser>[];
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _error;

  List<RemoteUser> get users => List<RemoteUser>.unmodifiable(_users);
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
      final List<RemoteUser> fetched = await _service.fetchUsers();
      _users
        ..clear()
        ..addAll(fetched);
      debugPrint('UserDirectoryProvider.load fetched ${fetched.length} users.');
      if (fetched.isEmpty) {
        _error = 'API responded successfully but returned 0 users.';
      }
      _hasLoaded = true;
    } catch (error, stackTrace) {
      debugPrint('UserDirectoryProvider.load failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      _error = error.toString();
      _hasLoaded = true;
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
    final String normalizedPassword = password.trim().toLowerCase();
    final String hashedPassword =
        md5.convert(utf8.encode(password)).toString().toLowerCase();
    final bool looksHashed = RegExp(r'^[a-f0-9]{32}$').hasMatch(normalizedPassword);

    try {
      final RemoteUser match = _users.firstWhere(
        (RemoteUser user) =>
            user.username.toLowerCase() == normalizedUsername &&
            (user.passwordHash == hashedPassword ||
                (looksHashed && user.passwordHash == normalizedPassword)),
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
