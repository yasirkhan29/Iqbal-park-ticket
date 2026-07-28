import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../models/discovered_server.dart';
import '../config/lan_constants.dart';
import 'hostname_service.dart';

/// Runs when this installation is the LAN **Server**:
/// - HTTP health on [LanConstants.httpPort] (hostname:port)
/// - UDP discovery responder advertising the **computer name**
class LanServerService {
  LanServerService({
    HostnameService? hostnameService,
    this.displayName = 'Iqbal Park Server',
  }) : _hostnameService = hostnameService ?? const HostnameService();

  final HostnameService _hostnameService;
  final String displayName;

  HttpServer? _http;
  RawDatagramSocket? _udp;
  StreamSubscription<RawSocketEvent>? _udpSub;
  bool _running = false;

  bool get isRunning => _running;
  String get hostname => _hostnameService.localHostname();
  int get httpPort => LanConstants.httpPort;
  String get hubUrl => LanConstants.hubBaseUrl(hostname);

  Map<String, dynamic> get advertisePayload => <String, dynamic>{
        'app': LanConstants.appId,
        'role': 'server',
        'hostname': hostname,
        'httpPort': LanConstants.httpPort,
        'displayName': displayName,
      };

  Future<void> start() async {
    if (kIsWeb) {
      debugPrint('LanServerService: not supported on web');
      return;
    }
    if (_running) return;

    await _startHttp();
    await _startUdp();
    _running = true;
    debugPrint(
      'LanServerService started as $hostname on :${LanConstants.httpPort} '
      '(discover :${LanConstants.discoveryPort})',
    );
  }

  Future<void> stop() async {
    await _udpSub?.cancel();
    _udpSub = null;
    _udp?.close();
    _udp = null;
    await _http?.close(force: true);
    _http = null;
    _running = false;
  }

  Future<void> _startHttp() async {
    _http = await HttpServer.bind(InternetAddress.anyIPv4, LanConstants.httpPort);
    _http!.listen((HttpRequest request) async {
      try {
        final String path = request.uri.path;
        if (path == '/parkpass/health' || path == '/parkpass/info') {
          final List<int> body = utf8.encode(jsonEncode(<String, dynamic>{
            ...advertisePayload,
            'status': 'ok',
            'time': DateTime.now().toIso8601String(),
          }));
          request.response.statusCode = 200;
          request.response.headers.contentType = ContentType.json;
          request.response.headers.add('Access-Control-Allow-Origin', '*');
          request.response.add(body);
        } else {
          request.response.statusCode = 404;
          request.response.write('ParkPass LAN hub');
        }
      } catch (error) {
        request.response.statusCode = 500;
        request.response.write(error.toString());
      } finally {
        await request.response.close();
      }
    });
  }

  Future<void> _startUdp() async {
    _udp = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      LanConstants.discoveryPort,
      reuseAddress: true,
    );
    _udp!.broadcastEnabled = true;
    final List<int> replyBytes = utf8.encode(jsonEncode(advertisePayload));

    _udpSub = _udp!.listen((RawSocketEvent event) {
      final Datagram? dg = _udp?.receive();
      if (dg == null) return;
      final String text = utf8.decode(dg.data, allowMalformed: true).trim();
      if (text != LanConstants.discoverMagic) return;
      try {
        _udp?.send(replyBytes, dg.address, dg.port);
      } catch (error) {
        debugPrint('LanServerService UDP reply failed: $error');
      }
    });
  }

  /// Probe a hub by **computer name** (preferred) or IP fallback.
  static Future<bool> probeHostname(
    String hostname, {
    int port = LanConstants.httpPort,
    Duration timeout = const Duration(seconds: 3),
    http.Client? client,
  }) async {
    final http.Client c = client ?? http.Client();
    final bool owned = client == null;
    try {
      final http.Response response = await c
          .get(LanConstants.healthUri(hostname, port: port))
          .timeout(timeout);
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (error) {
      debugPrint('probeHostname($hostname) failed: $error');
      return false;
    } finally {
      if (owned) c.close();
    }
  }

  static Future<bool> probeServer(
    DiscoveredServer server, {
    Duration timeout = const Duration(seconds: 3),
    http.Client? client,
  }) async {
    final String host = server.connectHost;
    if (host.isEmpty) return false;
    final bool byName = await probeHostname(
      host,
      port: server.httpPort,
      timeout: timeout,
      client: client,
    );
    if (byName) return true;
    // Fallback: reply IP if hostname DNS/NetBIOS failed.
    final String? ip = server.replyFromIp;
    if (ip == null || ip.isEmpty || ip == host) return false;
    return probeHostname(ip, port: server.httpPort, timeout: timeout, client: client);
  }
}
