import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../models/discovered_server.dart';
import '../../models/food_menu_item.dart';
import '../../models/order_record.dart';
import '../../models/remote_user.dart';
import '../../models/store_settings.dart';
import '../../models/sync_envelope.dart';
import '../../models/ticket_record.dart';
import '../config/lan_constants.dart';
import '../local/entity_serializers.dart';
import '../utils/pakistan_time.dart';
import 'hive_local_store.dart';
import 'hostname_service.dart';
import 'ticket_sequence_service.dart';

typedef LanIngestHandler = Future<void> Function(
  String kind,
  String entityId,
  Map<String, dynamic> payload,
);

/// Runs when this installation is the LAN **Server**:
/// - HTTP health + cached POS payloads on [LanConstants.httpPort]
/// - UDP discovery responder advertising computer name **and IPv4**
/// - POST [LanConstants.ingestPath] so client sales land in this PC's Hive
/// - POST [LanConstants.allocateTicketsPath] for a shared daily token sequence
class LanServerService {
  factory LanServerService({
    HostnameService? hostnameService,
    HiveLocalStore? store,
    TicketSequenceService? ticketSequence,
    String displayName = 'Iqbal Park Server',
  }) {
    final HiveLocalStore resolvedStore = store ?? HiveLocalStore();
    return LanServerService._(
      hostnameService: hostnameService ?? const HostnameService(),
      store: resolvedStore,
      ticketSequence: ticketSequence ?? TicketSequenceService(resolvedStore),
      displayName: displayName,
    );
  }

  LanServerService._({
    required HostnameService hostnameService,
    required HiveLocalStore store,
    required TicketSequenceService ticketSequence,
    required this.displayName,
  })  : _hostnameService = hostnameService,
        _store = store,
        _ticketSequence = ticketSequence;

  final HostnameService _hostnameService;
  final HiveLocalStore _store;
  final TicketSequenceService _ticketSequence;
  final String displayName;

  LanIngestHandler? onIngest;

  HttpServer? _http;
  RawDatagramSocket? _udp;
  StreamSubscription<RawSocketEvent>? _udpSub;
  bool _running = false;
  List<String> _ipv4s = <String>[];

  Future<void> refreshAddresses() async {
    _ipv4s = await _hostnameService.listLocalIpv4();
  }

  bool get isRunning => _running;
  String get hostname => _hostnameService.localHostname();
  int get httpPort => LanConstants.httpPort;
  String get hubUrl => LanConstants.hubBaseUrl(hostname);
  List<String> get ipv4Addresses => List<String>.unmodifiable(_ipv4s);

  Map<String, dynamic> get advertisePayload => <String, dynamic>{
        'app': LanConstants.appId,
        'role': 'server',
        'hostname': hostname,
        'httpPort': LanConstants.httpPort,
        'displayName': displayName,
        if (_ipv4s.isNotEmpty) 'ipv4': _ipv4s.first,
        'ipv4s': _ipv4s,
      };

  Future<void> start() async {
    if (kIsWeb) {
      debugPrint('LanServerService: not supported on web');
      return;
    }
    if (_running) return;

    _ipv4s = await _hostnameService.listLocalIpv4();
    await _startHttp();
    await _startUdp();
    _running = true;
    debugPrint(
      'LanServerService started as $hostname on :${LanConstants.httpPort} '
      'ipv4=${_ipv4s.join(",")} (discover :${LanConstants.discoveryPort})',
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
        await _handleHttp(request);
      } catch (error) {
        try {
          request.response.statusCode = 500;
          request.response.write(error.toString());
        } catch (_) {}
      } finally {
        try {
          await request.response.close();
        } catch (_) {}
      }
    });
  }

  Future<void> _handleHttp(HttpRequest request) async {
    if (request.method == 'OPTIONS') {
      request.response.statusCode = 204;
      request.response.headers.add('Access-Control-Allow-Origin', '*');
      request.response.headers.add(
        'Access-Control-Allow-Methods',
        'GET, POST, OPTIONS',
      );
      request.response.headers.add(
        'Access-Control-Allow-Headers',
        'Content-Type, Accept, X-API-KEY',
      );
      return;
    }

    final String path = request.uri.path;
    if (request.method == 'POST' && path == LanConstants.ingestPath) {
      await _handleIngest(request);
      return;
    }

    if (request.method == 'POST' &&
        path == LanConstants.allocateTicketsPath) {
      await _handleAllocateTickets(request);
      return;
    }

    if (path == '/parkpass/health' || path == '/parkpass/info') {
      await _writeJson(request, 200, <String, dynamic>{
        ...advertisePayload,
        'status': 'ok',
        'time': DateTime.now().toIso8601String(),
      });
      return;
    }

    if (path == '/mobile/userlist') {
      final List<RemoteUser> users = _store.loadUsers();
      if (users.isEmpty) {
        await _writeJson(request, 503, <String, dynamic>{
          'status_code': 0,
          'message': 'No cached users on this LAN server yet.',
        });
        return;
      }
      await _writeJson(request, 200, <String, dynamic>{
        'status_code': 1,
        'data': <String, dynamic>{
          'users': users.map(EntitySerializers.remoteUserToJson).toList(),
        },
      });
      return;
    }

    if (path == '/mobile/foodlist') {
      final List<FoodMenuItem> items = _store.loadFoodMenu();
      if (items.isEmpty) {
        await _writeJson(request, 503, <String, dynamic>{
          'status_code': 0,
          'message': 'No cached food menu on this LAN server yet.',
        });
        return;
      }
      await _writeJson(request, 200, <String, dynamic>{
        'status_code': 1,
        'data': <String, dynamic>{
          'food_items': items
              .where((FoodMenuItem i) => !i.isTicket)
              .map(EntitySerializers.foodItemToJson)
              .toList(),
          'ticket_items': items
              .where((FoodMenuItem i) => i.isTicket)
              .map(EntitySerializers.foodItemToJson)
              .toList(),
        },
      });
      return;
    }

    if (path == '/mobile/settinginfo') {
      final StoreSettings? settings = _store.loadSettings();
      if (settings == null) {
        await _writeJson(request, 503, <String, dynamic>{
          'status_code': 0,
          'message': 'No cached store settings on this LAN server yet.',
        });
        return;
      }
      await _writeJson(request, 200, <String, dynamic>{
        'status_code': 1,
        'data': EntitySerializers.storeSettingsToJson(settings),
      });
      return;
    }

    request.response.statusCode = 404;
    request.response.write('ParkPass LAN hub');
  }

  Future<void> _handleAllocateTickets(HttpRequest request) async {
    final String raw = await utf8.decoder.bind(request).join();
    if (raw.trim().isEmpty) {
      await _writeJson(request, 400, <String, dynamic>{
        'status': 'error',
        'message': 'Empty allocate body',
      });
      return;
    }
    final Object decoded = jsonDecode(raw);
    if (decoded is! Map) {
      await _writeJson(request, 400, <String, dynamic>{
        'status': 'error',
        'message': 'Allocate body must be a JSON object',
      });
      return;
    }
    final Map<String, dynamic> json = Map<String, dynamic>.from(decoded);
    final String branchId = (json['branchId'] ?? '').toString().trim();
    final Object? rawCount = json['count'];
    final int count = rawCount is int
        ? rawCount
        : rawCount is num
            ? rawCount.round()
            : int.tryParse((rawCount ?? '').toString()) ?? 0;
    if (branchId.isEmpty) {
      await _writeJson(request, 400, <String, dynamic>{
        'status': 'error',
        'message': 'branchId is required',
      });
      return;
    }
    if (count < 1 || count > 500) {
      await _writeJson(request, 400, <String, dynamic>{
        'status': 'error',
        'message': 'count must be between 1 and 500',
      });
      return;
    }
    try {
      // No Hive scan here: it decoded every stored order on each punch and
      // made client PCs slow. The seed is persisted per allocation, hydrated
      // at startup and raised on order ingest.
      final List<AllocatedTicketNumber> tickets =
          await _ticketSequence.allocate(
        branchId: branchId,
        count: count,
      );
      await _writeJson(request, 200, <String, dynamic>{
        'status': 'ok',
        'pakistanDate': PakistanTime.dateIso(),
        'tickets': tickets
            .map((AllocatedTicketNumber t) => t.toJson())
            .toList(),
      });
    } catch (error) {
      debugPrint('LanServerService allocate failed: $error');
      await _writeJson(request, 500, <String, dynamic>{
        'status': 'error',
        'message': error.toString(),
      });
    }
  }

  Future<void> _handleIngest(HttpRequest request) async {
    final String raw = await utf8.decoder.bind(request).join();
    if (raw.trim().isEmpty) {
      await _writeJson(request, 400, <String, dynamic>{
        'status': 'error',
        'message': 'Empty ingest body',
      });
      return;
    }
    final Object decoded = jsonDecode(raw);
    if (decoded is! Map) {
      await _writeJson(request, 400, <String, dynamic>{
        'status': 'error',
        'message': 'Ingest body must be a JSON object',
      });
      return;
    }
    final Map<String, dynamic> json = Map<String, dynamic>.from(decoded);
    final String kind = (json['kind'] ?? json['entityType'] ?? '').toString();
    final String id = (json['id'] ?? json['entityId'] ?? '').toString();
    final Object? rawPayload = json['payload'];
    if (kind.isEmpty || rawPayload is! Map) {
      await _writeJson(request, 400, <String, dynamic>{
        'status': 'error',
        'message': 'kind and payload are required',
      });
      return;
    }
    final Map<String, dynamic> payload = Map<String, dynamic>.from(rawPayload);
    try {
      await _applyIngest(kind, id, payload);
      await _writeJson(request, 200, <String, dynamic>{
        'status': 'ok',
        'kind': kind,
        'id': id,
      });
    } catch (error) {
      debugPrint('LanServerService ingest failed: $error');
      await _writeJson(request, 422, <String, dynamic>{
        'status': 'error',
        'message': error.toString(),
      });
    }
  }

  Future<void> _applyIngest(
    String kind,
    String id,
    Map<String, dynamic> payload,
  ) async {
    final SyncEntityType? type = _parseEntityType(kind);
    if (type == null) {
      throw FormatException('Unknown ingest kind: $kind');
    }
    switch (type) {
      case SyncEntityType.order:
        final OrderRecord order = EntitySerializers.orderFromJson(payload);
        await _store.saveOrder(order);
        await _raiseSequenceFor(order);
        break;
      case SyncEntityType.booking:
      case SyncEntityType.ticketVerify:
        await _store.saveBooking(EntitySerializers.bookingFromJson(payload));
        break;
      case SyncEntityType.closing:
        final String closingId = id.isNotEmpty
            ? id
            : (payload['id'] ?? '').toString();
        await _store.saveClosing(EntitySerializers.closingFromJson(payload));
        await _store.replacePending(
          entityType: SyncEntityType.closing,
          entityId: closingId,
          payload: payload,
          syncedLan: true,
          syncedCloud: payload['posSynced'] == true,
        );
        break;
      case SyncEntityType.ride:
        await _store.saveRide(EntitySerializers.rideFromJson(payload));
        break;
      case SyncEntityType.report:
        await _store.saveReport(EntitySerializers.reportFromJson(payload));
        break;
      case SyncEntityType.foodOrder:
        final String foodId = id.isNotEmpty
            ? id
            : DateTime.now().millisecondsSinceEpoch.toString();
        final bool alreadyOnPos = payload['posSynced'] == true;
        if (alreadyOnPos) {
          await _store.removePending(
            entityType: SyncEntityType.foodOrder,
            entityId: foodId,
          );
        } else {
          await _store.replacePending(
            entityType: SyncEntityType.foodOrder,
            entityId: foodId,
            payload: payload,
            syncedLan: true,
            syncedCloud: false,
          );
        }
        break;
    }
    final LanIngestHandler? handler = onIngest;
    if (handler != null) {
      await handler(type.name, id, payload);
    }
  }

  /// A client that fell back to its local sequence (hub unreachable) may have
  /// printed numbers ahead of ours; never re-issue them today.
  Future<void> _raiseSequenceFor(OrderRecord order) async {
    final int today = PakistanTime.dateKey();
    final Map<String, int> maxByBranch = <String, int>{};
    for (final TicketRecord ticket in order.tickets) {
      if (ticket.sequenceNo < 1) continue;
      if (PakistanTime.dateKey(ticket.date) != today) continue;
      final String branchId =
          ticket.branchId.isEmpty ? order.branchId : ticket.branchId;
      if (branchId.isEmpty) continue;
      final int current = maxByBranch[branchId] ?? 0;
      if (ticket.sequenceNo > current) maxByBranch[branchId] = ticket.sequenceNo;
    }
    for (final MapEntry<String, int> entry in maxByBranch.entries) {
      await _ticketSequence.ensureAtLeast(
        branchId: entry.key,
        nextSequence: entry.value + 1,
      );
    }
  }

  static SyncEntityType? _parseEntityType(String kind) {
    for (final SyncEntityType type in SyncEntityType.values) {
      if (type.name == kind) return type;
    }
    return null;
  }

  Future<void> _writeJson(
    HttpRequest request,
    int status,
    Map<String, dynamic> json,
  ) async {
    final List<int> body = utf8.encode(jsonEncode(json));
    request.response.statusCode = status;
    request.response.headers.contentType = ContentType.json;
    request.response.headers.add('Access-Control-Allow-Origin', '*');
    request.response.add(body);
  }

  Future<void> _startUdp() async {
    _udp = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      LanConstants.discoveryPort,
      reuseAddress: true,
    );
    _udp!.broadcastEnabled = true;

    _udpSub = _udp!.listen((RawSocketEvent event) {
      final Datagram? dg = _udp?.receive();
      if (dg == null) return;
      final String text = utf8.decode(dg.data, allowMalformed: true).trim();
      if (text != LanConstants.discoverMagic) return;
      try {
        final List<int> replyBytes = utf8.encode(jsonEncode(advertisePayload));
        _udp?.send(replyBytes, dg.address, dg.port);
      } catch (error) {
        debugPrint('LanServerService UDP reply failed: $error');
      }
    });
  }

  /// Probe a hub by IP or computer name.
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

  /// GET /parkpass/health and parse a [DiscoveredServer] (includes advertised IP).
  static Future<DiscoveredServer?> fetchServerInfo(
    String host, {
    int port = LanConstants.httpPort,
    Duration timeout = const Duration(seconds: 3),
    http.Client? client,
  }) async {
    final http.Client c = client ?? http.Client();
    final bool owned = client == null;
    try {
      final http.Response response = await c
          .get(LanConstants.healthUri(host, port: port))
          .timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }
      final Map<String, dynamic> json =
          jsonDecode(response.body) as Map<String, dynamic>;
      if ((json['app'] ?? '').toString() != LanConstants.appId) return null;
      return DiscoveredServer.fromJson(
        json,
        replyFromIp: LanConstants.isIpv4(host) ? host : null,
      );
    } catch (error) {
      debugPrint('fetchServerInfo($host) failed: $error');
      return null;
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
    final bool first = await probeHostname(
      host,
      port: server.httpPort,
      timeout: timeout,
      client: client,
    );
    if (first) return true;
    final String? ip = server.replyFromIp;
    if (ip == null || ip.isEmpty || ip == host) return false;
    if (await probeHostname(
      ip,
      port: server.httpPort,
      timeout: timeout,
      client: client,
    )) {
      return true;
    }
    if (server.hostname.isEmpty || server.hostname == host) return false;
    return probeHostname(
      server.hostname,
      port: server.httpPort,
      timeout: timeout,
      client: client,
    );
  }
}
