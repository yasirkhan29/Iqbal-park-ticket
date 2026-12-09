import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/denomination.dart';
import '../../models/food_menu_item.dart';
import '../config/api_config.dart';
import '../network/pos_get.dart';

class RemoteSavedOrder {
  const RemoteSavedOrder({
    required this.orderId,
    required this.saleInvoice,
    required this.tokenNo,
    required this.orderStatus,
  });

  factory RemoteSavedOrder.fromJson(Map<String, dynamic> json) {
    return RemoteSavedOrder(
      orderId: (json['order_id'] ?? '').toString(),
      saleInvoice: (json['saleinvoice'] ?? '').toString().trim(),
      tokenNo: (json['tokenno'] ?? '').toString().trim(),
      orderStatus: (json['order_status'] ?? '').toString().trim(),
    );
  }

  final String orderId;
  final String saleInvoice;
  final String tokenNo;
  final String orderStatus;
}

class FoodOrderApiService {
  FoodOrderApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<List<FoodMenuItem>> fetchFoodItems() async {
    final http.Response response = await posOrHubGet(
      _client,
      hubPath: '/mobile/foodlist',
      cloudUri: ApiConfig.foodListUri(),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Food list request failed (${response.statusCode}).');
    }

    final Map<String, dynamic> json =
        jsonDecode(response.body) as Map<String, dynamic>;
    if (json['status_code'] != 1) {
      throw Exception((json['message'] ?? 'Invalid food list response.').toString());
    }

    final dynamic rawFood =
        (json['data'] as Map<String, dynamic>?)?['food_items'];
    final dynamic rawTickets =
        (json['data'] as Map<String, dynamic>?)?['ticket_items'];
    
    final List<FoodMenuItem> allItems = <FoodMenuItem>[];

    if (rawFood is List) {
      allItems.addAll(
        rawFood
            .whereType<Object?>()
            .map((Object? item) => Map<String, dynamic>.from(item as Map))
            .map(FoodMenuItem.fromJson)
            .where((FoodMenuItem item) => item.id.isNotEmpty && item.title.isNotEmpty),
      );
    }
    
    if (rawTickets is List) {
      allItems.addAll(
        rawTickets
            .whereType<Object?>()
            .map((Object? item) {
              final map = Map<String, dynamic>.from(item as Map);
              map['is_ticket'] = true;
              return map;
            })
            .map(FoodMenuItem.fromJson)
            .where((FoodMenuItem item) => item.id.isNotEmpty && item.title.isNotEmpty),
      );
    }

    return allItems;
  }

  /// Generous on purpose: a timeout after the server already saved would
  /// retry and duplicate, but no timeout lets one hung request block the
  /// whole sync queue.
  static const Duration _saveTimeout = Duration(seconds: 30);

  Future<List<RemoteSavedOrder>> saveOrder(Map<String, dynamic> payload) async {
    final http.Response response = await _client
        .post(
          ApiConfig.saveOrderUri(),
          headers: const <String, String>{
            'Content-Type': 'application/json',
            'X-API-KEY': ApiConfig.apiKeyHeader,
            'Accept': 'application/json',
          },
          body: jsonEncode(payload),
        )
        .timeout(_saveTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Save order request failed (${response.statusCode}).');
    }

    final Map<String, dynamic> json =
        jsonDecode(response.body) as Map<String, dynamic>;
    if (json['status_code'] != 1) {
      throw Exception((json['message'] ?? 'Unable to save order.').toString());
    }

    final dynamic rawOrders = (json['data'] as Map<String, dynamic>?)?['orders'];
    if (rawOrders is! List) {
      return const <RemoteSavedOrder>[];
    }

    return rawOrders
        .whereType<Object?>()
        .map((Object? order) => Map<String, dynamic>.from(order as Map))
        .map(RemoteSavedOrder.fromJson)
        .toList();
  }

  Future<String?> saveCashClosing(Map<String, dynamic> localPayload) async {
    // Convert local payload to the API expected payload.
    final List<dynamic> counts = localPayload['counts'] as List<dynamic>? ?? <dynamic>[];
    final Map<String, int> noteArray = <String, int>{};
    double closedAmount = 0;
    
    for (final dynamic countItem in counts) {
      if (countItem is Map) {
        final int value = int.tryParse(countItem['value']?.toString() ?? '0') ?? 0;
        final int count = int.tryParse(countItem['count']?.toString() ?? '0') ?? 0;
        if (value > 0 && count > 0) {
          noteArray[value.toString()] = count;
          closedAmount += value * count;
        }
      }
    }

    final List<double> otherArray =
        ((localPayload['otherAmounts'] as List<dynamic>?) ?? const <dynamic>[])
            .map(OtherAmount.tryParse)
            .whereType<OtherAmount>()
            .map((OtherAmount o) => o.amount)
            .toList();
    for (final double amount in otherArray) {
      closedAmount += amount;
    }

    final List<Map<String, dynamic>> otherDetails =
        ((localPayload['otherAmounts'] as List<dynamic>?) ?? const <dynamic>[])
            .map(OtherAmount.tryParse)
            .whereType<OtherAmount>()
            .map(
              (OtherAmount o) => <String, dynamic>{
                'amount': o.amount,
                'description': o.description,
              },
            )
            .toList();

    // "2026-07-29T14:30:00.000" -> "2026-07-29 14:30:00"
    String timeStr = (localPayload['closedAt'] ?? '').toString();
    if (timeStr.contains('T')) {
      timeStr = timeStr.replaceFirst('T', ' ').split('.').first;
    }

    final Map<String, dynamic> apiPayload = <String, dynamic>{
      'closings': <Map<String, dynamic>>[
        <String, dynamic>{
          'user_id': int.tryParse(localPayload['userId']?.toString() ?? '0') ?? 0,
          'time': timeStr,
          'sale_amount': double.tryParse(localPayload['saleAmount']?.toString() ?? '0') ?? 0.0,
          'closed_amount': closedAmount,
          'note_array': noteArray,
          'other_array': otherArray,
          'other_details': otherDetails,
          'description': (localPayload['notes'] ?? '').toString(),
        },
      ],
    };

    final http.Response response = await _client
        .post(
          ApiConfig.saveCashClosingUri(),
          headers: const <String, String>{
            'Content-Type': 'application/json',
            'X-API-KEY': ApiConfig.apiKeyHeader,
            'Accept': 'application/json',
          },
          body: jsonEncode(apiPayload),
        )
        .timeout(_saveTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Save cash closing request failed (${response.statusCode}).');
    }

    final Map<String, dynamic> json =
        jsonDecode(response.body) as Map<String, dynamic>;
    if (json['status_code'] != 1) {
      throw Exception((json['message'] ?? 'Unable to save cash closing.').toString());
    }

    try {
      final dynamic closings = (json['data'] as Map<String, dynamic>?)?['closings'];
      if (closings is List && closings.isNotEmpty) {
        final dynamic first = closings.first;
        if (first is Map) {
          return first['id']?.toString();
        }
      }
    } catch (_) {}

    return null;
  }
}
