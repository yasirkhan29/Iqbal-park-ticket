import 'package:http/http.dart' as http;

import '../config/api_config.dart';

/// GET a POS mobile endpoint. Prefer the paired LAN hub; if it is down,
/// fall through to the online POS so a booth can refresh from either side.
Future<http.Response> posOrHubGet(
  http.Client client, {
  required String hubPath,
  required Uri cloudUri,
  Map<String, String>? headers,
}) async {
  final Map<String, String> hdrs = headers ??
      const <String, String>{
        'X-API-KEY': ApiConfig.apiKeyHeader,
        'Accept': 'application/json',
      };
  final Uri? hub = ApiConfig.lanHubUri(hubPath);
  if (hub != null) {
    try {
      final http.Response local = await client
          .get(hub, headers: hdrs)
          .timeout(const Duration(seconds: 4));
      if (local.statusCode >= 200 && local.statusCode < 300) {
        return local;
      }
    } catch (_) {}
  }

  return client
      .get(cloudUri, headers: hdrs)
      .timeout(const Duration(seconds: 6));
}
