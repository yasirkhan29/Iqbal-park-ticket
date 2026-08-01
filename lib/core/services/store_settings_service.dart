import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/store_settings.dart';
import '../config/api_config.dart';

class StoreSettingsService {
  StoreSettingsService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<StoreSettings> fetchSettings() async {
    final http.Response response = await _client.get(
      ApiConfig.settingInfoUri(),
      headers: const <String, String>{
        'X-API-KEY': ApiConfig.apiKeyHeader,
        'Accept': 'application/json',
      },
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Settings request failed (${response.statusCode}).');
    }

    final Map<String, dynamic> json =
        jsonDecode(response.body) as Map<String, dynamic>;
    final dynamic code = json['status_code'];
    final bool ok = code == 1 ||
        code == '1' ||
        (json['status']?.toString().toLowerCase() == 'success');
    if (!ok || json['data'] is! Map<String, dynamic>) {
      throw Exception(
        (json['message'] ?? 'Invalid settings response.').toString(),
      );
    }

    return StoreSettings.fromJson(json['data'] as Map<String, dynamic>);
  }
}
