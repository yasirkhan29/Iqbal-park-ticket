import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/store_settings.dart';

class StoreSettingsService {
  StoreSettingsService({http.Client? client}) : _client = client ?? http.Client();

  static final Uri _endpoint =
      Uri.parse('https://poshotel.softpitch.net/mobile/settinginfo');

  final http.Client _client;

  Future<StoreSettings> fetchSettings() async {
    final http.Response response = await _client.get(
      _endpoint,
      headers: const <String, String>{
        'X-API-KEY': 'APIKEY112233',
        'Cookie': 'ci_session=2o63aooip7kgvose61549pk2kq9m89mj',
      },
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Settings request failed (${response.statusCode}).');
    }

    final Map<String, dynamic> json =
        jsonDecode(response.body) as Map<String, dynamic>;
    if (json['status_code'] != 1 || json['data'] is! Map<String, dynamic>) {
      throw Exception((json['message'] ?? 'Invalid settings response.').toString());
    }

    return StoreSettings.fromJson(json['data'] as Map<String, dynamic>);
  }
}
