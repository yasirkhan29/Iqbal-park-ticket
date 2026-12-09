import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/sync_envelope.dart';
import '../config/api_config.dart';
import '../config/lan_constants.dart';
import '../utils/trusted_clock.dart';
import 'ticket_sequence_service.dart';

/// Client → LAN server ingest (tickets, orders, closings, cloud payloads).
class LanHubClient {
  LanHubClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<void> ingest({
    required SyncEntityType entityType,
    required String entityId,
    required Map<String, dynamic> payload,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final String? hub = ApiConfig.lanHubUrl;
    if (hub == null || hub.isEmpty) {
      throw StateError('LAN hub is not configured');
    }
    final Uri uri = Uri.parse('$hub${LanConstants.ingestPath}');
    final http.Response response = await _client
        .post(
          uri,
          headers: const <String, String>{
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'kind': entityType.name,
            'id': entityId,
            'payload': payload,
          }),
        )
        .timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'LAN ingest failed (${response.statusCode}): ${response.body}',
      );
    }
  }

  /// Ask the LAN server for the next [count] token numbers (shared, daily).
  Future<List<AllocatedTicketNumber>> allocateTickets({
    required String branchId,
    required int count,
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final String? hub = ApiConfig.lanHubUrl;
    if (hub == null || hub.isEmpty) {
      throw StateError('LAN hub is not configured');
    }
    final Uri uri = Uri.parse('$hub${LanConstants.allocateTicketsPath}');
    final http.Response response = await _client
        .post(
          uri,
          headers: const <String, String>{
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'branchId': branchId,
            'count': count,
          }),
        )
        .timeout(timeout);
    TrustedClock.recordHubDate(response.headers['date']);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Token allocate failed (${response.statusCode}): ${response.body}',
      );
    }
    final Object decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw Exception('Token allocate returned invalid JSON.');
    }
    final Object? raw = decoded['tickets'];
    if (raw is! List) {
      throw Exception('Token allocate returned no tickets.');
    }
    final List<AllocatedTicketNumber> tickets = raw
        .whereType<Object?>()
        .map((Object? item) => AllocatedTicketNumber.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
    if (tickets.length != count) {
      throw Exception(
        'Token allocate returned ${tickets.length} numbers, expected $count.',
      );
    }
    return tickets;
  }
}
