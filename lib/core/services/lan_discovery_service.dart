import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../models/discovered_server.dart';
import '../config/lan_constants.dart';

/// UDP + HTTP LAN scan. Broadcast often fails on a two-PC direct cable
/// (no router), so we also unicast UDP and HTTP-probe the local /24.
class LanDiscoveryService {
  /// Discover request and collect replies for [timeout].
  Future<List<DiscoveredServer>> discover({
    Duration timeout = const Duration(seconds: 4),
  }) async {
    if (kIsWeb) return const <DiscoveredServer>[];

    RawDatagramSocket? socket;
    final Map<String, DiscoveredServer> found = <String, DiscoveredServer>{};

    void add(DiscoveredServer server) {
      if (server.connectHost.isEmpty) return;
      final String key = server.hostname.trim().isNotEmpty
          ? server.hostname.toLowerCase()
          : server.connectHost.toLowerCase();
      final DiscoveredServer? existing = found[key];
      if (existing == null) {
        found[key] = server;
        return;
      }
      if ((existing.replyFromIp == null || existing.replyFromIp!.isEmpty) &&
          server.replyFromIp != null &&
          server.replyFromIp!.isNotEmpty) {
        found[key] = existing.copyWith(replyFromIp: server.replyFromIp);
      }
    }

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
          add(
            DiscoveredServer.fromJson(
              json,
              replyFromIp: dg.address.address,
            ),
          );
        } catch (_) {}
      });

      final List<int> payload = utf8.encode(LanConstants.discoverMagic);
      final List<String> localIps = await _localIpv4();
      final Set<String> targets = <String>{
        '255.255.255.255',
        '192.168.0.255',
        '192.168.1.255',
      };
      for (final String ip in localIps) {
        final String? broadcast = _guessBroadcast(ip);
        if (broadcast != null) targets.add(broadcast);
      }

      for (final String target in targets) {
        try {
          socket.send(
            payload,
            InternetAddress(target),
            LanConstants.discoveryPort,
          );
        } catch (_) {}
      }

      final List<String> subnetHosts = _subnetHosts(localIps);
      for (final String ip in subnetHosts) {
        try {
          socket.send(
            payload,
            InternetAddress(ip),
            LanConstants.discoveryPort,
          );
        } catch (_) {}
      }

      await _httpProbeSubnet(subnetHosts, add);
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

  Future<void> _httpProbeSubnet(
    List<String> hosts,
    void Function(DiscoveredServer server) add,
  ) async {
    const int chunk = 32;
    for (int i = 0; i < hosts.length; i += chunk) {
      final int end = i + chunk > hosts.length ? hosts.length : i + chunk;
      await Future.wait(
        hosts.sublist(i, end).map((String ip) async {
          final DiscoveredServer? server = await _probeHttp(ip);
          if (server != null) add(server);
        }),
      );
    }
  }

  Future<DiscoveredServer?> _probeHttp(String ip) async {
    final HttpClient client = HttpClient();
    client.connectionTimeout = const Duration(milliseconds: 400);
    client.idleTimeout = const Duration(milliseconds: 400);
    try {
      final HttpClientRequest request = await client.getUrl(
        LanConstants.healthUri(ip),
      );
      request.headers.set(HttpHeaders.connectionHeader, 'close');
      final HttpClientResponse response = await request.close().timeout(
            const Duration(milliseconds: 500),
          );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }
      final String body = await response.transform(utf8.decoder).join();
      final Map<String, dynamic> json =
          jsonDecode(body) as Map<String, dynamic>;
      if (json['app'] != LanConstants.appId) return null;
      if ((json['role'] ?? '').toString() != 'server') return null;
      return DiscoveredServer.fromJson(json, replyFromIp: ip);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<List<String>> _localIpv4() async {
    try {
      final List<String> out = <String>[];
      for (final NetworkInterface iface in await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      )) {
        for (final InternetAddress addr in iface.addresses) {
          if (addr.isLoopback) continue;
          out.add(addr.address);
        }
      }
      return out;
    } catch (_) {
      return const <String>[];
    }
  }

  List<String> _subnetHosts(List<String> localIps) {
    final Set<String> hosts = <String>{};
    final Set<String> skip = localIps.toSet();
    for (final String ip in localIps) {
      final List<String> parts = ip.split('.');
      if (parts.length != 4) continue;
      final String prefix = '${parts[0]}.${parts[1]}.${parts[2]}';
      for (int i = 1; i <= 254; i++) {
        final String host = '$prefix.$i';
        if (!skip.contains(host)) hosts.add(host);
      }
    }
    return hosts.toList();
  }

  String? _guessBroadcast(String ip) {
    final List<String> parts = ip.split('.');
    if (parts.length != 4) return null;
    return '${parts[0]}.${parts[1]}.${parts[2]}.255';
  }
}
