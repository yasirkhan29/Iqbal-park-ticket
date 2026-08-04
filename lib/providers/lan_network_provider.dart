import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../core/config/api_config.dart';
import '../core/config/lan_constants.dart';
import '../core/local/hive_boxes.dart';
import '../core/local/hive_database.dart';
import '../core/services/hostname_service.dart';
import '../core/services/lan_discovery_service.dart';
import '../core/services/lan_server_service.dart';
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

/// Client / Server role, hostname-based discovery, and connection status.
///
/// Client pairing (hostname + port + optional IP) is stored in Hive so a booth
/// remembers its server across power cycles. Temporary outages use
/// [LanConnectionStatus.reconnecting] and auto-retry — pairing is only cleared
/// by an explicit Disconnect.
class LanNetworkProvider extends ChangeNotifier {
  LanNetworkProvider({
    HostnameService? hostnameService,
    LanDiscoveryService? discoveryService,
    LanServerService? serverService,
  })  : _hostnameService = hostnameService ?? const HostnameService(),
        _discovery = discoveryService ?? LanDiscoveryService(),
        _serverService = serverService ?? LanServerService();

  static const String _roleKey = 'lan_role';
  static const String _pairedHostKey = 'lan_paired_hostname';
  static const String _pairedPortKey = 'lan_paired_port';
  static const String _pairedNameKey = 'lan_paired_display_name';
  static const String _pairedIpKey = 'lan_paired_ip';

  static const Duration _reconnectInitial = Duration(seconds: 5);
  static const Duration _reconnectMax = Duration(seconds: 30);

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
  Duration _reconnectDelay = _reconnectInitial;
  bool _reconnectInFlight = false;

  LanRole get role => _role;
  bool get isServer => _role == LanRole.server;
  bool get isClient => _role == LanRole.client;
  LanConnectionStatus get status => _status;
  String? get statusMessage => _statusMessage;
  List<DiscoveredServer> get discovered =>
      List<DiscoveredServer>.unmodifiable(_discovered);
  DiscoveredServer? get pairedServer => _pairedServer;
  String get localHostname => _hostnameService.localHostname();
  String get serverShareHint =>
      '$localHostname  ·  port ${LanConstants.httpPort}';
  bool get isConnected =>
      _status == LanConnectionStatus.connected ||
      _status == LanConnectionStatus.hosting;
  bool get isScanning => _status == LanConnectionStatus.scanning;
  bool get isReconnecting => _status == LanConnectionStatus.reconnecting;
  bool get hasStoredPair => _hasStoredPair();

  Future<void> bootstrap() async {
    if (_booted) return;
    _booted = true;
    _loadPersisted();
    if (_role == LanRole.server) {
      await _startHosting();
    } else if (_pairedServer != null) {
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
      _cancelReconnect();
      _discovered.clear();
      // Keep Hive pairing so switching back to Client restores the last server.
      _pairedServer = null;
      await _startHosting();
    } else {
      await _serverService.stop();
      _loadPersisted();
      if (_pairedServer != null) {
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
    _cancelReconnect();
    _setStatus(LanConnectionStatus.scanning, 'Scanning LAN for servers…');
    _discovered.clear();
    notifyListeners();

    try {
      final List<DiscoveredServer> found = await _discovery.discover();
      _discovered
        ..clear()
        ..addAll(found);
      if (found.isEmpty) {
        if (_hasStoredPair() && _pairedServer != null) {
          _setStatus(
            LanConnectionStatus.reconnecting,
            'No server broadcast yet — waiting for ${_pairedServer!.hostname}',
          );
          _scheduleReconnect();
        } else {
          _setStatus(
            LanConnectionStatus.failed,
            'No ParkPass server found on LAN. Is a machine set to Server?',
          );
        }
      } else {
        _setStatus(
          LanConnectionStatus.idle,
          'Found ${found.length} server(s). Select one to connect.',
        );
      }
    } catch (error) {
      _setStatus(LanConnectionStatus.failed, 'Scan failed: $error');
    }
    notifyListeners();
  }

  Future<bool> connectTo(
    DiscoveredServer server, {
    bool persist = true,
  }) async {
    if (_role != LanRole.client) return false;
    _setStatus(
      LanConnectionStatus.connecting,
      'Connecting to ${server.hostname}…',
    );
    notifyListeners();

    final bool ok = await LanServerService.probeServer(server);
    if (!ok) {
      _pairedServer = server.copyWith(connected: false);
      if (_hasStoredPair() || _pairedMatchesStored(server)) {
        _setStatus(
          LanConnectionStatus.reconnecting,
          'Waiting for ${server.hostname} — will reconnect when server is on',
        );
        notifyListeners();
        _scheduleReconnect();
      } else {
        _setStatus(
          LanConnectionStatus.failed,
          'Failed to reach ${server.hostname}:${server.httpPort}',
        );
        notifyListeners();
      }
      return false;
    }

    _cancelReconnect();
    _reconnectDelay = _reconnectInitial;
    _pairedServer = server.copyWith(connected: true);
    // Prefer computer name in the hub URL — not a changing IP.
    await ApiConfig.setLanHub(
      LanConstants.hubBaseUrl(server.connectHost, port: server.httpPort),
    );
    if (persist) await _persistPaired(server);
    _setStatus(
      LanConnectionStatus.connected,
      'Connected with ${server.hostname} — success',
    );
    notifyListeners();
    return true;
  }

  Future<void> disconnectClient() async {
    if (_role != LanRole.client) return;
    _cancelReconnect();
    _pairedServer = null;
    await _clearPaired();
    ApiConfig.clearLanHub();
    _setStatus(LanConnectionStatus.idle, 'Disconnected');
    notifyListeners();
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
        'Waiting for ${_pairedServer!.hostname} — will reconnect when server is on',
      );
      notifyListeners();
      _scheduleReconnect();
    }
  }

  Future<void> _startHosting() async {
    try {
      await _serverService.start();
      await ApiConfig.setLanHub(_serverService.hubUrl);
      _setStatus(
        LanConnectionStatus.hosting,
        'Hosting as $localHostname — clients should connect to this name',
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

  void _scheduleReconnect() {
    if (_role != LanRole.client || _pairedServer == null) return;
    if (_status == LanConnectionStatus.connected ||
        _status == LanConnectionStatus.connecting ||
        _status == LanConnectionStatus.scanning) {
      return;
    }
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(_reconnectDelay, () {
      unawaited(_attemptReconnect());
    });
  }

  Future<void> _attemptReconnect() async {
    if (_reconnectInFlight) return;
    if (_role != LanRole.client || _pairedServer == null) return;
    if (_status == LanConnectionStatus.connected) return;

    _reconnectInFlight = true;
    try {
      final bool ok = await connectTo(_pairedServer!, persist: false);
      if (!ok) {
        final int nextSec = (_reconnectDelay.inSeconds * 2)
            .clamp(_reconnectInitial.inSeconds, _reconnectMax.inSeconds);
        _reconnectDelay = Duration(seconds: nextSec);
        _scheduleReconnect();
      }
    } finally {
      _reconnectInFlight = false;
    }
  }

  void _cancelReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _reconnectDelay = _reconnectInitial;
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
        final String? ip = meta.get(_pairedIpKey)?.toString();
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
      return host != null && host.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  bool _pairedMatchesStored(DiscoveredServer server) {
    try {
      final Box<dynamic> meta = HiveDatabase.box(HiveBoxes.meta);
      final String? host = meta.get(_pairedHostKey)?.toString();
      return host != null &&
          host.toLowerCase() == server.hostname.toLowerCase();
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
    final String? ip = server.replyFromIp?.trim();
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
    _cancelReconnect();
    _serverService.stop();
    super.dispose();
  }
}
