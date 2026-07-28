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
  failed,
  hosting,
}

/// Client / Server role, hostname-based discovery, and connection status.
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

  final HostnameService _hostnameService;
  final LanDiscoveryService _discovery;
  final LanServerService _serverService;

  LanRole _role = LanRole.client;
  LanConnectionStatus _status = LanConnectionStatus.idle;
  String? _statusMessage;
  final List<DiscoveredServer> _discovered = <DiscoveredServer>[];
  DiscoveredServer? _pairedServer;
  bool _booted = false;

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
      _discovered.clear();
      _pairedServer = null;
      await _clearPaired();
      await _startHosting();
    } else {
      await _serverService.stop();
      ApiConfig.clearLanHub();
      _setStatus(LanConnectionStatus.idle, 'Scan LAN for a ParkPass server');
      notifyListeners();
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
      if (found.isEmpty) {
        _setStatus(
          LanConnectionStatus.failed,
          'No ParkPass server found on LAN. Is a machine set to Server?',
        );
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
      _setStatus(
        LanConnectionStatus.failed,
        'Failed to reach ${server.hostname}:${server.httpPort}',
      );
      notifyListeners();
      return false;
    }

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
    final bool ok = await LanServerService.probeServer(paired);
    if (ok) {
      _pairedServer = paired.copyWith(connected: true);
      _setStatus(
        LanConnectionStatus.connected,
        'Connected with ${paired.hostname} — success',
      );
    } else {
      _pairedServer = paired.copyWith(connected: false);
      _setStatus(
        LanConnectionStatus.failed,
        'Connection to ${paired.hostname} failed',
      );
    }
    notifyListeners();
    return ok;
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

  void _loadPersisted() {
    try {
      final Box<dynamic> meta = HiveDatabase.box(HiveBoxes.meta);
      final String roleName = (meta.get(_roleKey) ?? LanRole.client.name).toString();
      _role = LanRole.values.firstWhere(
        (LanRole r) => r.name == roleName,
        orElse: () => LanRole.client,
      );
      final String? host = meta.get(_pairedHostKey)?.toString();
      if (host != null && host.isNotEmpty) {
        _pairedServer = DiscoveredServer(
          hostname: host,
          httpPort:
              int.tryParse((meta.get(_pairedPortKey) ?? '8787').toString()) ??
                  8787,
          displayName:
              (meta.get(_pairedNameKey) ?? host).toString(),
        );
      }
    } catch (error) {
      debugPrint('LanNetworkProvider._loadPersisted: $error');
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
  }

  Future<void> _clearPaired() async {
    final Box<dynamic> meta = HiveDatabase.box(HiveBoxes.meta);
    await meta.delete(_pairedHostKey);
    await meta.delete(_pairedPortKey);
    await meta.delete(_pairedNameKey);
  }

  void _setStatus(LanConnectionStatus status, String message) {
    _status = status;
    _statusMessage = message;
  }

  @override
  void dispose() {
    _serverService.stop();
    super.dispose();
  }
}
