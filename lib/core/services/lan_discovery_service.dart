import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../models/discovered_server.dart';
import '../config/lan_constants.dart';

/// UDP LAN scan: clients ask "who is ParkPass server?", servers reply with hostname.
class LanDiscoveryService {
  /// Broadcast discover request and collect replies for [timeout].
  Future<List<DiscoveredServer>> discover({
    Duration timeout = const Duration(seconds: 3),
  }) async {
    if (kIsWeb) return const <DiscoveredServer>[];

    RawDatagramSocket? socket;
    final Map<String, DiscoveredServer> found = <String, DiscoveredServer>{};

    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;

      final StreamSubscription<RawSocketEvent> sub = socket.listen((_) {
        final Datagram? dg = socket?.receive();
        if (dg == null) return;
        try {
          final String text = utf8.decode(dg.data);
          final Map<String, dynamic> json =
              jsonDecode(text) as Map<String, dynamic>;
          if (json['app'] != LanConstants.appId) return;
          if ((json['role'] ?? '').toString() != 'server') return;

          final DiscoveredServer server = DiscoveredServer.fromJson(
            json,
            replyFromIp: dg.address.address,
          );
          if (server.connectHost.isEmpty) return;
          found[server.hostname.toLowerCase()] = server;
        } catch (_) {}
      });

      final List<int> payload = utf8.encode(LanConstants.discoverMagic);
      // Limited broadcast + all-ones broadcast (Windows often needs both).
      for (final String target in <String>['255.255.255.255', '192.168.0.255', '192.168.1.255']) {
        try {
          socket.send(
            payload,
            InternetAddress(target),
            LanConstants.discoveryPort,
          );
        } catch (_) {}
      }
      // Also probe common subnet broadcasts from local interfaces.
      try {
        for (final NetworkInterface iface in await NetworkInterface.list(
          type: InternetAddressType.IPv4,
          includeLinkLocal: false,
        )) {
          for (final InternetAddress addr in iface.addresses) {
            final String? broadcast = _guessBroadcast(addr.address);
            if (broadcast == null) continue;
            try {
              socket.send(
                payload,
                InternetAddress(broadcast),
                LanConstants.discoveryPort,
              );
            } catch (_) {}
          }
        }
      } catch (_) {}

      await Future<void>.delayed(timeout);
      await sub.cancel();
    } catch (error) {
      debugPrint('LanDiscoveryService.discover failed: $error');
    } finally {
      socket?.close();
    }

    final List<DiscoveredServer> list = found.values.toList()
      ..sort(
        (DiscoveredServer a, DiscoveredServer b) =>
            a.hostname.toLowerCase().compareTo(b.hostname.toLowerCase()),
      );
    return list;
  }

  String? _guessBroadcast(String ip) {
    final List<String> parts = ip.split('.');
    if (parts.length != 4) return null;
    return '${parts[0]}.${parts[1]}.${parts[2]}.255';
  }
}
