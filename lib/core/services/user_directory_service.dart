import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../models/remote_user.dart';
import '../config/api_config.dart';

class UserDirectoryService {
  UserDirectoryService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<List<RemoteUser>> fetchUsers() async {
    late final http.Response response;
    try {
      response = await _client
          .get(
            ApiConfig.userListUri(),
            headers: const <String, String>{
              'X-API-KEY': ApiConfig.apiKeyHeader,
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw Exception(
        'POS user list timed out (${ApiConfig.posBaseUrl}). Check internet and try again.',
      );
    } on http.ClientException catch (error) {
      if (kIsWeb) {
        throw Exception(
          'Browser blocked user API request (CORS). Postman works, but web app cannot call this API until the server allows cross-origin requests.',
        );
      }
      throw Exception('Users request failed: $error');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Users request failed (${response.statusCode}).');
    }

    final Map<String, dynamic> json =
        jsonDecode(response.body) as Map<String, dynamic>;
    if (json['status_code'] != 1) {
      throw Exception((json['message'] ?? 'Invalid users response.').toString());
    }

    final dynamic rawUsers = (json['data'] as Map<String, dynamic>?)?['users'];
    if (rawUsers is! List) {
      return const <RemoteUser>[];
    }

    return rawUsers
        .whereType<Object?>()
        .map((Object? user) => Map<String, dynamic>.from(user as Map))
        .map(RemoteUser.fromJson)
        .where((RemoteUser user) => user.username.isNotEmpty)
        .toList();
  }
}
