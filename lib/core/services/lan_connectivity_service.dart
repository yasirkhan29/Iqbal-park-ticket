import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../../providers/lan_network_provider.dart';
import 'lan_server_service.dart';

/// Detects whether the booth can reach the LAN hub (hostname) / network.
///
/// When a [LanNetworkProvider] is attached:
/// - Server role → available while hosting
/// - Client role → probes paired hub via computer name
class LanConnectivityService extends ChangeNotifier {
  LanConnectivityService({
    Connectivity? connectivity,
    http.Client? client,
    Duration probeTimeout = const Duration(seconds: 3),
    Duration probeInterval = const Duration(seconds: 12),
  })  : _connectivity = connectivity ?? Connectivity(),
        _client = client ?? http.Client(),
        _probeTimeout = probeTimeout,
        _probeInterval = probeInterval;

  final Connectivity _connectivity;
  final http.Client _client;
  final Duration _probeTimeout;
  final Duration _probeInterval;

  LanNetworkProvider? _lanNetwork;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _probeTimer;

  bool _lanAvailable = false;
  bool _checking = false;
  String? _lastError;
  DateTime? _lastCheckedAt;

  bool get lanAvailable => _lanAvailable;
  bool get isOffline => !_lanAvailable;
  bool get checking => _checking;
  String? get lastError => _lastError;
  DateTime? get lastCheckedAt => _lastCheckedAt;

  void attachLanNetwork(LanNetworkProvider lan) {
    _lanNetwork?.removeListener(_onLanNetworkChanged);
    _lanNetwork = lan;
    lan.addListener(_onLanNetworkChanged);
  }

  void _onLanNetworkChanged() {
    checkNow();
  }

  Future<void> start() async {
    await checkNow();
    _subscription ??= _connectivity.onConnectivityChanged.listen(
      (List<ConnectivityResult> _) => checkNow(),
    );
    _probeTimer ??= Timer.periodic(_probeInterval, (_) => checkNow());
  }

  Future<bool> checkNow() async {
    if (_checking) return _lanAvailable;
    _checking = true;

    try {
      final LanNetworkProvider? lan = _lanNetwork;
      if (lan != null && lan.isServer) {
        final bool hosting = lan.isConnected;
        _setAvailability(
          hosting,
          error: hosting ? null : (lan.statusMessage ?? 'Server not hosting'),
        );
        return hosting;
      }

      if (lan != null && lan.isClient && lan.pairedServer != null) {
        final bool ok =
            await LanServerService.probeServer(lan.pairedServer!);
        _setAvailability(
          ok,
          error: ok
              ? null
              : 'Paired server unreachable: ${lan.pairedServer!.hostname}',
        );
        // Keep LanNetworkProvider status in sync without wiping local pairing.
        if (ok) {
          await lan.onServerReachable();
        } else {
          lan.onServerUnreachable();
        }
        return ok;
      }

      final List<ConnectivityResult> results =
          await _connectivity.checkConnectivity();
      final bool hasLink = results.any(
        (ConnectivityResult r) =>
            r == ConnectivityResult.wifi ||
            r == ConnectivityResult.ethernet ||
            r == ConnectivityResult.mobile ||
            r == ConnectivityResult.vpn ||
            r == ConnectivityResult.other,
      );

      if (!hasLink) {
        _setAvailability(false, error: 'No network interface');
        return false;
      }

      final bool reachable = await _probeServer();
      _setAvailability(
        reachable,
        error: reachable
            ? null
            : 'Server unreachable at ${ApiConfig.healthUri()}',
      );
      return reachable;
    } catch (error) {
      _setAvailability(false, error: error.toString());
      return false;
    } finally {
      _checking = false;
      _lastCheckedAt = DateTime.now();
      notifyListeners();
    }
  }

  Future<bool> _probeServer() async {
    try {
      final http.Response response = await _client
          .get(
            ApiConfig.healthUri(),
            headers: const <String, String>{
              'X-API-KEY': ApiConfig.apiKeyHeader,
              'Accept': 'application/json',
            },
          )
          .timeout(_probeTimeout);
      return response.statusCode >= 200 && response.statusCode < 500;
    } catch (error) {
      debugPrint('LanConnectivityService probe failed: $error');
      return false;
    }
  }

  void _setAvailability(bool available, {String? error}) {
    final bool changed = available != _lanAvailable || error != _lastError;
    _lanAvailable = available;
    _lastError = error;
    if (changed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _lanNetwork?.removeListener(_onLanNetworkChanged);
    _subscription?.cancel();
    _probeTimer?.cancel();
    _client.close();
    super.dispose();
  }
}
