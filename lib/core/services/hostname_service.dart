import 'dart:io';

import 'package:flutter/foundation.dart';

/// Resolves this machine's LAN computer name (hostname).
class HostnameService {
  const HostnameService();

  /// Windows/macOS/Linux: `Platform.localHostname`.
  /// Web: not available — returns a placeholder.
  String localHostname() {
    if (kIsWeb) return 'web-client';
    try {
      final String name = Platform.localHostname.trim();
      if (name.isEmpty) return 'unknown-pc';
      // Strip domain suffix if present (PC.local → PC).
      final int dot = name.indexOf('.');
      if (dot > 0) return name.substring(0, dot);
      return name;
    } catch (error) {
      debugPrint('HostnameService.localHostname failed: $error');
      return 'unknown-pc';
    }
  }
}
