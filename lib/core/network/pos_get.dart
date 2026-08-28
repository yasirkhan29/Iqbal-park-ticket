import 'package:http/http.dart' as http;

import '../config/api_config.dart';

/// GET a POS mobile endpoint. When a LAN hub is paired, talk to that IP
/// only — never fall through to the cloud (DNS hangs with no internet).
Future<http.Response> posOrHubGet(
  http.Client client, {
  required String hubPath,
  required Uri cloudUri,
  Map<String, String>? headers,
}) {
  final Uri? hub = ApiConfig.lanHubUri(hubPath);
  final Uri uri = hub ?? cloudUri;
  final Duration timeout = hub != null
      ? const Duration(seconds: 4)
      : const Duration(seconds: 6);
  return client
      .get(
        uri,
        headers: headers ??
            const <String, String>{
              'X-API-KEY': ApiConfig.apiKeyHeader,
              'Accept': 'application/json',
            },
      )
      .timeout(timeout);
}
