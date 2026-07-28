import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/food_menu_item.dart';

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

  static final Uri _foodListEndpoint = Uri.parse(
    'https://poshotel.softpitch.net/mobile/foodlist?APIKEY=112233',
  );
  static final Uri _saveOrderEndpoint =
      Uri.parse('https://poshotel.softpitch.net/mobile/save_order');

  final http.Client _client;

  Future<List<FoodMenuItem>> fetchFoodItems() async {
    final http.Response response = await _client.get(
      _foodListEndpoint,
      headers: const <String, String>{
        'X-API-KEY': 'APIKEY112233',
        'Cookie': 'ci_session=g7ipepbft07raje7ugjj9d04akd9a2qt',
        'Accept': 'application/json',
      },
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Food list request failed (${response.statusCode}).');
    }

    final Map<String, dynamic> json =
        jsonDecode(response.body) as Map<String, dynamic>;
    if (json['status_code'] != 1) {
      throw Exception((json['message'] ?? 'Invalid food list response.').toString());
    }

    final dynamic rawItems =
        (json['data'] as Map<String, dynamic>?)?['food_items'];
    if (rawItems is! List) {
      return const <FoodMenuItem>[];
    }

    return rawItems
        .whereType<Object?>()
        .map((Object? item) => Map<String, dynamic>.from(item as Map))
        .map(FoodMenuItem.fromJson)
        .where((FoodMenuItem item) => item.id.isNotEmpty && item.title.isNotEmpty)
        .toList();
  }

  Future<List<RemoteSavedOrder>> saveOrder(Map<String, dynamic> payload) async {
    final http.Response response = await _client.post(
      _saveOrderEndpoint,
      headers: const <String, String>{
        'Content-Type': 'application/json',
        'X-API-KEY': 'APIKEY112233',
        'Cookie': 'ci_session=2o63aooip7kgvose61549pk2kq9m89mj',
        'Accept': 'application/json',
      },
      body: jsonEncode(payload),
    );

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
}
