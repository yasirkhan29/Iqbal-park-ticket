import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../utils/trusted_clock.dart';
import '../../providers/lan_network_provider.dart';
import 'lan_server_service.dart';

/// Detects whether the booth can reach the LAN hub and/or cloud POS.
///
/// When a [LanNetworkProvider] is attached:
/// - Server role → available while hosting, otherwise POS cloud
/// - Client role → paired hub first, then POS cloud fallback
/// - Unpaired → POS `{posBaseUrl}/mobile/settinginfo`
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
  bool _posAvailable = false;
  bool _checking = false;
  Completer<bool>? _inFlight;
  String? _lastError;
  DateTime? _lastCheckedAt;

  bool get lanAvailable => _lanAvailable;
  bool get posAvailable => _posAvailable;
  bool get isOffline => !_lanAvailable && !_posAvailable;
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
    final Completer<bool>? existing = _inFlight;
    if (existing != null) return existing.future;

    final Completer<bool> done = Completer<bool>();
    _inFlight = done;
    _checking = true;

    try {
      final bool result = await _probeAvailability();
      done.complete(result);
      return result;
    } catch (error) {
      _setAvailability(false, error: error.toString());
      if (!done.isCompleted) done.complete(false);
      return false;
    } finally {
      _checking = false;
      _inFlight = null;
      _lastCheckedAt = DateTime.now();
      notifyListeners();
    }
  }

  Future<bool> _probeAvailability() async {
    final LanNetworkProvider? lan = _lanNetwork;
    if (lan != null && lan.isServer) {
      final bool hosting = lan.isConnected;
      if (hosting) {
        _setAvailability(true);
        unawaited(_refreshPosAvailability());
        return true;
      }
      // Hosting is down — still allow POS cloud (login / menu / orders).
    }

    if (lan != null && lan.isClient && lan.pairedServer != null) {
      final bool lanOk = await LanServerService.probeServer(lan.pairedServer!);
      if (lanOk) {
        await lan.onServerReachable();
      } else {
        lan.onServerUnreachable();
      }
      final bool posOk = await _probePos();
      _posAvailable = posOk;
      _setAvailability(
        lanOk,
        error: lanOk
            ? null
            : (posOk
                ? 'LAN server unreachable — using Hive + online POS'
                : 'LAN server unreachable'),
      );
      return lanOk || posOk;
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

    final bool reachable = await _probePos();
    _posAvailable = reachable;
    _setAvailability(
      reachable,
      error: reachable
          ? null
          : 'POS unreachable at ${ApiConfig.settingInfoUri()}',
    );
    return reachable;
  }

  Future<void> _refreshPosAvailability() async {
    final bool ok = await _probePos();
    if (ok == _posAvailable) return;
    _posAvailable = ok;
    notifyListeners();
  }

  Future<bool> _probePos() async {
    if (!ApiConfig.hasPosBaseUrl) return false;
    try {
      final http.Response response = await _client
          .get(
            ApiConfig.settingInfoUri(),
            headers: const <String, String>{
              'X-API-KEY': ApiConfig.apiKeyHeader,
              'Accept': 'application/json',
            },
          )
          .timeout(_probeTimeout);
      TrustedClock.recordCloudDate(response.headers['date']);
      return response.statusCode >= 200 && response.statusCode < 500;
    } catch (error) {
      debugPrint('LanConnectivityService POS probe failed: $error');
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
