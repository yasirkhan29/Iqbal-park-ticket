import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/sync_envelope.dart';
import '../config/api_config.dart';
import '../config/lan_constants.dart';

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
}
