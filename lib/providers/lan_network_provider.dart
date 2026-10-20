import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../core/config/api_config.dart';
import '../core/config/lan_constants.dart';
import '../core/local/hive_boxes.dart';
import '../core/local/hive_database.dart';
import '../core/services/hive_local_store.dart';
import '../core/services/hostname_service.dart';
import '../core/services/lan_discovery_service.dart';
import '../core/services/lan_server_service.dart';
import '../core/services/ticket_sequence_service.dart';
import '../models/discovered_server.dart';
import '../models/lan_role.dart';

enum LanConnectionStatus {
  idle,
  scanning,
  connecting,
  connected,
  /// Paired server is known locally but temporarily unreachable.
  reconnecting,
  failed,
  hosting,
}

/// Client / Server role, IP-based pairing, and connection status.
///
/// Pairing (hostname + port + IPv4) is stored in Hive so a booth reconnects
/// after a power cut without scanning. Only Disconnect clears the pair.
/// Temporary outages use [LanConnectionStatus.reconnecting] and a watchdog.
class LanNetworkProvider extends ChangeNotifier {
  LanNetworkProvider({
    HostnameService? hostnameService,
    LanDiscoveryService? discoveryService,
    LanServerService? serverService,
    HiveLocalStore? store,
    TicketSequenceService? ticketSequence,
  })  : _hostnameService = hostnameService ?? const HostnameService(),
        _discovery = discoveryService ?? LanDiscoveryService(),
        _serverService = serverService ??
            LanServerService(
              store: store ?? HiveLocalStore(),
              ticketSequence: ticketSequence,
            );

  static const String _roleKey = 'lan_role';
  static const String _pairedHostKey = 'lan_paired_hostname';
  static const String _pairedPortKey = 'lan_paired_port';
  static const String _pairedNameKey = 'lan_paired_display_name';
  static const String _pairedIpKey = 'lan_paired_ip';

  static const Duration _reconnectEvery = Duration(seconds: 2);
  static const Duration _watchdogEvery = Duration(seconds: 3);
  static const Duration _hostRetryEvery = Duration(seconds: 4);

  final HostnameService _hostnameService;
  final LanDiscoveryService _discovery;
  final LanServerService _serverService;

  LanRole _role = LanRole.client;
  LanConnectionStatus _status = LanConnectionStatus.idle;
  String? _statusMessage;
  final List<DiscoveredServer> _discovered = <DiscoveredServer>[];
  DiscoveredServer? _pairedServer;
  bool _booted = false;
  Timer? _reconnectTimer;
  Timer? _watchdog;
  Timer? _hostWatchdog;
  bool _connectInFlight = false;
  List<String> _localIpv4 = <String>[];

  LanRole get role => _role;
  bool get isServer => _role == LanRole.server;
  bool get isClient => _role == LanRole.client;
  LanConnectionStatus get status => _status;
  String? get statusMessage => _statusMessage;
  List<DiscoveredServer> get discovered =>
      List<DiscoveredServer>.unmodifiable(_discovered);
  DiscoveredServer? get pairedServer => _pairedServer;
  String get localHostname => _hostnameService.localHostname();
  List<String> get localIpv4Addresses =>
      List<String>.unmodifiable(_localIpv4);
  String get primaryIpv4 =>
      _localIpv4.isEmpty ? '' : _localIpv4.first;
  String get serverShareHint {
    final String ip = primaryIpv4;
    if (ip.isEmpty) {
      return '$localHostname  ·  port ${LanConstants.httpPort}';
    }
    return '$localHostname  ·  $ip:${LanConstants.httpPort}';
  }
  bool get isConnected =>
      _status == LanConnectionStatus.connected ||
      _status == LanConnectionStatus.hosting;
  bool get isScanning => _status == LanConnectionStatus.scanning;
  bool get isReconnecting => _status == LanConnectionStatus.reconnecting;
  bool get hasStoredPair => _hasStoredPair();

  void attachIngestHandler(LanIngestHandler handler) {
    _serverService.onIngest = handler;
  }

  Future<void> bootstrap() async {
    if (_booted) return;
    _booted = true;
    await _refreshLocalIpv4();
    _loadPersisted();
    await _restoreHubUrl();
    if (_role == LanRole.server) {
      await _startHosting();
      _startHostWatchdog();
    } else if (_pairedServer != null) {
      _startClientWatchdog();
      await connectTo(_pairedServer!, persist: false);
    } else {
      _setStatus(LanConnectionStatus.idle, 'Choose a server on the LAN');
    }
  }

  Future<void> setRole(LanRole role) async {
    if (_role == role && _booted) return;
    _role = role;
    await _persistRole();

    if (role == LanRole.server) {
      _stopClientWatchdog();
      _cancelReconnect();
      _discovered.clear();
      // Keep Hive pairing so switching back to Client restores the last server.
      _pairedServer = null;
      await _startHosting();
      _startHostWatchdog();
    } else {
      _stopHostWatchdog();
      await _serverService.stop();
      _loadPersisted();
      await _restoreHubUrl();
      if (_pairedServer != null) {
        _startClientWatchdog();
        await connectTo(_pairedServer!, persist: false);
      } else {
        ApiConfig.clearLanHub();
        _setStatus(LanConnectionStatus.idle, 'Scan LAN for a ParkPass server');
        notifyListeners();
      }
    }
  }

  Future<void> scanForServers() async {
    if (_role != LanRole.client) return;
    _setStatus(LanConnectionStatus.scanning, 'Scanning LAN for servers…');
    _discovered.clear();
    notifyListeners();

    try {
      final List<DiscoveredServer> found = await _discovery.discover();
      _discovered
        ..clear()
        ..addAll(found);

      if (_pairedServer != null) {
        final DiscoveredServer target =
            _bestScanMatch(found) ?? _pairedServer!;
        _setStatus(
          LanConnectionStatus.reconnecting,
          'Reconnecting to saved server ${_pairLabel(target)}…',
        );
        notifyListeners();
        await connectTo(target, persist: true);
        return;
      }

      if (found.isEmpty) {
        _setStatus(
          LanConnectionStatus.failed,
          'No ParkPass server found on LAN. Type the server IP and tap Connect.',
        );
      } else {
        _setStatus(
          LanConnectionStatus.idle,
          'Found ${found.length} server(s). Select one to connect.',
        );
      }
    } catch (error) {
      if (_pairedServer != null) {
        _setStatus(
          LanConnectionStatus.reconnecting,
          'Scan failed — still reconnecting to saved IP',
        );
        _scheduleReconnect();
      } else {
        _setStatus(LanConnectionStatus.failed, 'Scan failed: $error');
      }
    }
    notifyListeners();
  }

  Future<bool> connectTo(
    DiscoveredServer server, {
    bool persist = true,
  }) async {
    if (_role != LanRole.client) return false;
    if (_connectInFlight) return false;

    _connectInFlight = true;
    try {
      final DiscoveredServer resolved = _withPersistedIp(server);
      _pairedServer = resolved.copyWith(connected: false);
      if (persist) await _persistPaired(resolved);
      await _restoreHubUrl();
      _startClientWatchdog();
      _setStatus(
        LanConnectionStatus.connecting,
        'Connecting to ${_pairLabel(resolved)}…',
      );
      notifyListeners();

      final bool ok = await LanServerService.probeServer(resolved);
      if (!ok) {
        if (_hasStoredPair() || persist) {
          _setStatus(
            LanConnectionStatus.reconnecting,
            'Waiting for ${_pairLabel(resolved)} — auto-reconnect, no need to scan',
          );
          notifyListeners();
          _scheduleReconnect();
        } else {
          _setStatus(
            LanConnectionStatus.failed,
            'Failed to reach ${resolved.hostname}:${resolved.httpPort}',
          );
          notifyListeners();
        }
        return false;
      }

      _cancelReconnect();
      _pairedServer = resolved.copyWith(connected: true);
      await ApiConfig.setLanHub(
        LanConstants.hubBaseUrl(resolved.connectHost, port: resolved.httpPort),
      );
      await _persistPaired(resolved);
      _setStatus(
        LanConnectionStatus.connected,
        'Connected with ${_pairLabel(resolved)} — tickets sync to this server',
      );
      notifyListeners();
      return true;
    } finally {
      _connectInFlight = false;
    }
  }

  Future<void> disconnectClient() async {
    if (_role != LanRole.client) return;
    _stopClientWatchdog();
    _cancelReconnect();
    _pairedServer = null;
    await _clearPaired();
    ApiConfig.clearLanHub();
    _setStatus(LanConnectionStatus.idle, 'Disconnected');
    notifyListeners();
  }

  /// Direct-cable / no-router: type `192.168.0.100` (or host:port) and connect.
  Future<bool> connectByAddress(String raw) async {
    if (_role != LanRole.client) return false;
    final ({String host, int port}) parsed = LanConstants.parseHostPort(raw);
    if (parsed.host.isEmpty) {
      _setStatus(
        LanConnectionStatus.failed,
        'Enter the server IP, e.g. 192.168.0.100',
      );
      notifyListeners();
      return false;
    }
    _setStatus(
      LanConnectionStatus.connecting,
      'Connecting to ${parsed.host}…',
    );
    notifyListeners();

    DiscoveredServer? info = await LanServerService.fetchServerInfo(
      parsed.host,
      port: parsed.port,
    );
    final bool isIp = LanConstants.isIpv4(parsed.host);
    info ??= DiscoveredServer(
      hostname: parsed.host,
      httpPort: parsed.port,
      displayName: isIp ? 'ParkPass Server (${parsed.host})' : parsed.host,
      replyFromIp: isIp ? parsed.host : null,
    );
    if (info.replyFromIp == null && isIp) {
      info = info.copyWith(replyFromIp: parsed.host);
    }
    return connectTo(info);
  }

  Future<bool> recheckConnection() async {
    if (_role == LanRole.server) {
      return _serverService.isRunning;
    }
    final DiscoveredServer? paired = _pairedServer;
    if (paired == null) return false;
    return connectTo(paired, persist: false);
  }

  /// Called by [LanConnectivityService] when the paired hub responds.
  Future<void> onServerReachable() async {
    if (_role != LanRole.client || _pairedServer == null) return;
    if (_status == LanConnectionStatus.connected ||
        _status == LanConnectionStatus.connecting) {
      return;
    }
    await connectTo(_pairedServer!, persist: false);
  }

  /// Called when the paired hub probe fails — keep local pairing.
  void onServerUnreachable() {
    if (_role != LanRole.client || _pairedServer == null) return;
    if (_status == LanConnectionStatus.reconnecting) {
      _scheduleReconnect();
      return;
    }
    if (_status == LanConnectionStatus.connected ||
        _status == LanConnectionStatus.connecting ||
        _status == LanConnectionStatus.failed) {
      _pairedServer = _pairedServer!.copyWith(connected: false);
      _setStatus(
        LanConnectionStatus.reconnecting,
        'Waiting for ${_pairLabel(_pairedServer!)} — auto-reconnect, no need to scan',
      );
      notifyListeners();
      _scheduleReconnect();
    }
  }

  Future<void> _refreshLocalIpv4() async {
    try {
      _localIpv4 = await _hostnameService.listLocalIpv4();
    } catch (error) {
      debugPrint('LanNetworkProvider._refreshLocalIpv4: $error');
      _localIpv4 = <String>[];
    }
  }

  Future<void> _startHosting() async {
    try {
      await _refreshLocalIpv4();
      ApiConfig.clearLanHub();
      await _serverService.start();
      final String ipBit =
          primaryIpv4.isEmpty ? localHostname : '$primaryIpv4:${LanConstants.httpPort}';
      _setStatus(
        LanConnectionStatus.hosting,
        'Hosting as $localHostname — clients connect to $ipBit',
      );
    } catch (error) {
      debugPrint('LanNetworkProvider._startHosting failed: $error');
      _setStatus(
        LanConnectionStatus.failed,
        'Could not start server (port ${LanConstants.httpPort} in use?): $error',
      );
    }
    notifyListeners();
  }

  void _startClientWatchdog() {
    _watchdog?.cancel();
    _watchdog = Timer.periodic(_watchdogEvery, (_) {
      if (_role != LanRole.client || _pairedServer == null) return;
      if (_status == LanConnectionStatus.connected ||
          _status == LanConnectionStatus.connecting) {
        return;
      }
      unawaited(_attemptReconnect());
    });
  }

  void _stopClientWatchdog() {
    _watchdog?.cancel();
    _watchdog = null;
  }

  void _startHostWatchdog() {
    _hostWatchdog?.cancel();
    _hostWatchdog = Timer.periodic(_hostRetryEvery, (_) {
      unawaited(_ensureHosting());
    });
  }

  void _stopHostWatchdog() {
    _hostWatchdog?.cancel();
    _hostWatchdog = null;
  }

  Future<void> _ensureHosting() async {
    if (_role != LanRole.server) return;
    final List<String> before = List<String>.from(_localIpv4);
    await _refreshLocalIpv4();
    if (!_serverService.isRunning) {
      await _startHosting();
      return;
    }
    try {
      await _serverService.refreshAddresses();
    } catch (error) {
      debugPrint('LanNetworkProvider.refreshAddresses: $error');
    }
    if (!listEquals(before, _localIpv4)) {
      notifyListeners();
    }
  }

  void _scheduleReconnect() {
    if (_role != LanRole.client || _pairedServer == null) return;
    if (_status == LanConnectionStatus.connected ||
        _status == LanConnectionStatus.connecting) {
      return;
    }
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(_reconnectEvery, () {
      unawaited(_attemptReconnect());
    });
  }

  Future<void> _attemptReconnect() async {
    if (_connectInFlight) return;
    if (_role != LanRole.client || _pairedServer == null) return;
    if (_status == LanConnectionStatus.connected ||
        _status == LanConnectionStatus.connecting) {
      return;
    }

    DiscoveredServer resolved = _withPersistedIp(_pairedServer!);
    if (!LanConstants.isIpv4(resolved.connectHost)) {
      try {
        final List<DiscoveredServer> found = await _discovery.discover();
        final DiscoveredServer? match = _bestScanMatch(found);
        if (match != null) {
          resolved = _withPersistedIp(match);
        }
      } catch (error) {
        debugPrint('LanNetworkProvider reconnect scan: $error');
      }
    }

    _connectInFlight = true;
    bool reachable = false;
    try {
      reachable = await LanServerService.probeServer(resolved);
    } finally {
      _connectInFlight = false;
    }

    if (!reachable) {
      _pairedServer = resolved.copyWith(connected: false);
      if (_status != LanConnectionStatus.reconnecting) {
        _setStatus(
          LanConnectionStatus.reconnecting,
          'Waiting for ${_pairLabel(resolved)} — auto-reconnect, no need to scan',
        );
        notifyListeners();
      }
      _scheduleReconnect();
      return;
    }

    await connectTo(resolved, persist: true);
  }

  void _cancelReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  Future<void> _restoreHubUrl() async {
    final DiscoveredServer? paired = _pairedServer;
    if (paired == null) return;
    final String host = paired.connectHost.trim();
    if (host.isEmpty) return;
    await ApiConfig.setLanHub(
      LanConstants.hubBaseUrl(host, port: paired.httpPort),
    );
  }

  DiscoveredServer _withPersistedIp(DiscoveredServer server) {
    String? ip = server.replyFromIp?.trim();
    if (ip == null || ip.isEmpty) {
      if (LanConstants.isIpv4(server.hostname)) {
        ip = server.hostname.trim();
      } else if (LanConstants.isIpv4(server.connectHost)) {
        ip = server.connectHost.trim();
      }
    }
    if (ip != null && ip.isNotEmpty && ip != server.replyFromIp) {
      return server.copyWith(replyFromIp: ip);
    }
    return server;
  }

  DiscoveredServer? _bestScanMatch(List<DiscoveredServer> found) {
    final DiscoveredServer? stored = _pairedServer;
    if (stored == null) return null;
    for (final DiscoveredServer s in found) {
      if (_samePair(stored, s)) return s;
    }
    return null;
  }

  bool _samePair(DiscoveredServer a, DiscoveredServer b) {
    if (a.hostname.isNotEmpty &&
        b.hostname.isNotEmpty &&
        a.hostname.toLowerCase() == b.hostname.toLowerCase()) {
      return true;
    }
    final String aIp = a.connectHost.trim();
    final String bIp = b.connectHost.trim();
    if (aIp.isNotEmpty && bIp.isNotEmpty && aIp == bIp) return true;
    final String? aReply = a.replyFromIp?.trim();
    final String? bReply = b.replyFromIp?.trim();
    if (aReply != null && bReply != null && aReply == bReply) return true;
    return false;
  }

  String _pairLabel(DiscoveredServer server) {
    final String ip = server.replyFromIp?.trim() ?? '';
    if (ip.isNotEmpty) return ip;
    return server.hostname;
  }

  void _loadPersisted() {
    try {
      final Box<dynamic> meta = HiveDatabase.box(HiveBoxes.meta);
      final String roleName =
          (meta.get(_roleKey) ?? LanRole.client.name).toString();
      _role = LanRole.values.firstWhere(
        (LanRole r) => r.name == roleName,
        orElse: () => LanRole.client,
      );
      final String? host = meta.get(_pairedHostKey)?.toString();
      if (host != null && host.isNotEmpty) {
        String? ip = meta.get(_pairedIpKey)?.toString();
        if ((ip == null || ip.isEmpty) && LanConstants.isIpv4(host)) {
          ip = host;
        }
        _pairedServer = DiscoveredServer(
          hostname: host,
          httpPort:
              int.tryParse((meta.get(_pairedPortKey) ?? '8787').toString()) ??
                  8787,
          displayName: (meta.get(_pairedNameKey) ?? host).toString(),
          replyFromIp: (ip != null && ip.isNotEmpty) ? ip : null,
        );
      } else {
        _pairedServer = null;
      }
    } catch (error) {
      debugPrint('LanNetworkProvider._loadPersisted: $error');
    }
  }

  bool _hasStoredPair() {
    try {
      final Box<dynamic> meta = HiveDatabase.box(HiveBoxes.meta);
      final String? host = meta.get(_pairedHostKey)?.toString();
      final String? ip = meta.get(_pairedIpKey)?.toString();
      return (host != null && host.isNotEmpty) ||
          (ip != null && ip.isNotEmpty);
    } catch (_) {
      return false;
    }
  }

  Future<void> _persistRole() async {
    final Box<dynamic> meta = HiveDatabase.box(HiveBoxes.meta);
    await meta.put(_roleKey, _role.name);
  }

  Future<void> _persistPaired(DiscoveredServer server) async {
    final Box<dynamic> meta = HiveDatabase.box(HiveBoxes.meta);
    await meta.put(_pairedHostKey, server.hostname);
    await meta.put(_pairedPortKey, server.httpPort);
    await meta.put(_pairedNameKey, server.displayName);
    String? ip = server.replyFromIp?.trim();
    if (ip == null || ip.isEmpty) {
      if (LanConstants.isIpv4(server.hostname)) {
        ip = server.hostname.trim();
      } else if (LanConstants.isIpv4(server.connectHost)) {
        ip = server.connectHost.trim();
      }
    }
    if (ip != null && ip.isNotEmpty) {
      await meta.put(_pairedIpKey, ip);
    }
  }

  Future<void> _clearPaired() async {
    final Box<dynamic> meta = HiveDatabase.box(HiveBoxes.meta);
    await meta.delete(_pairedHostKey);
    await meta.delete(_pairedPortKey);
    await meta.delete(_pairedNameKey);
    await meta.delete(_pairedIpKey);
  }

  void _setStatus(LanConnectionStatus status, String message) {
    _status = status;
    _statusMessage = message;
  }

  @override
  void dispose() {
    _stopClientWatchdog();
    _stopHostWatchdog();
    _cancelReconnect();
    _serverService.stop();
    super.dispose();
  }
}
