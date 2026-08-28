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

  /// IPv4 addresses on this PC (no loopback / link-local). Used for
  /// direct-cable setups where DNS/NetBIOS cannot resolve the computer name.
  Future<List<String>> listLocalIpv4() async {
    if (kIsWeb) return const <String>[];
    try {
      final List<String> out = <String>[];
      for (final NetworkInterface iface in await NetworkInterface.list(
        includeLinkLocal: false,
        type: InternetAddressType.IPv4,
      )) {
        for (final InternetAddress addr in iface.addresses) {
          if (addr.isLoopback) continue;
          if (!out.contains(addr.address)) {
            out.add(addr.address);
          }
        }
      }
      return out;
    } catch (error) {
      debugPrint('HostnameService.listLocalIpv4 failed: $error');
      return const <String>[];
    }
  }
}
