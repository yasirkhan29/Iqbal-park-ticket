import 'package:hive/hive.dart';

import '../local/hive_boxes.dart';
import '../local/hive_database.dart';

/// SoftPitch POS endpoints + optional ParkPass LAN hub (hostname:port).
class ApiConfig {
  ApiConfig._();

  static const String examplePosBaseUrl =
      'https://ticket.pleasureland.com.pk';
  static const String _legacyPosBaseUrl = 'https://poshotel.softpitch.net';
  static const String _posMetaKey = 'pos_base_url';
  static const String _lanHubMetaKey = 'lan_hub_url';

  /// SoftPitch / POS API host (food, users, settings). Empty until set in Settings.
  static String posBaseUrl = '';

  /// True after a POS base URL has been saved in Settings.
  static bool get hasPosBaseUrl => posBaseUrl.trim().isNotEmpty;

  /// ParkPass LAN hub — always prefer `http://COMPUTERNAME:8787`.
  static String? lanHubUrl;

  /// Back-compat alias used by older settings field.
  static String get baseUrl => lanHubUrl ?? posBaseUrl;

  static const String apiKeyHeader = 'APIKEY112233';
  static const String apiKeyQuery = '112233';

  static Uri foodListUri() =>
      Uri.parse('$posBaseUrl/mobile/foodlist?APIKEY=$apiKeyQuery');

  static Uri saveOrderUri() => Uri.parse('$posBaseUrl/mobile/save_order');

  static Uri saveCashClosingUri() => Uri.parse('$posBaseUrl/mobile/save_cash_data');

  static Uri userListUri() => Uri.parse('$posBaseUrl/mobile/userlist');

  static Uri settingInfoUri() => Uri.parse('$posBaseUrl/mobile/settinginfo');

  /// LAN hub path when paired (`http://192.168.0.100:8787/mobile/...`).
  static Uri? lanHubUri(String path) {
    final String? hub = lanHubUrl;
    if (hub == null || hub.isEmpty) return null;
    final String p = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$hub$p');
  }

  /// LAN hub health when paired; otherwise SoftPitch settings probe.
  static Uri healthUri() {
    final String? hub = lanHubUrl;
    if (hub != null && hub.isNotEmpty) {
      return Uri.parse('$hub/parkpass/health');
    }
    return Uri.parse('$posBaseUrl/mobile/settinginfo');
  }

  static void loadFromHive() {
    try {
      final Box<dynamic> meta = HiveDatabase.box(HiveBoxes.meta);
      final String? pos = meta.get(_posMetaKey)?.toString();
      if (pos != null && pos.trim().isNotEmpty) {
        posBaseUrl = _normalizePosBaseUrl(pos);
        if (posBaseUrl != pos.trim().replaceAll(RegExp(r'/+$'), '')) {
          meta.put(_posMetaKey, posBaseUrl);
        }
      }
      // Migrate old single base URL key if present.
      final String? legacy = meta.get('lan_base_url')?.toString();
      if ((pos == null || pos.isEmpty) &&
          legacy != null &&
          legacy.trim().isNotEmpty) {
        posBaseUrl = _normalizePosBaseUrl(legacy);
        meta.put(_posMetaKey, posBaseUrl);
      }
      final String? hub = meta.get(_lanHubMetaKey)?.toString();
      if (hub != null && hub.trim().isNotEmpty) {
        lanHubUrl = hub.trim().replaceAll(RegExp(r'/+$'), '');
      }
    } catch (_) {}
  }

  static Future<void> setBaseUrl(String url) => setPosBaseUrl(url);

  static String _normalizePosBaseUrl(String url) {
    String cleaned = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (cleaned.isEmpty) return '';
    if (cleaned.toLowerCase() == _legacyPosBaseUrl) {
      return examplePosBaseUrl;
    }
    if (!cleaned.contains('://')) {
      cleaned = 'https://$cleaned';
    }
    return cleaned;
  }

  static Future<void> setPosBaseUrl(String url) async {
    final String cleaned = _normalizePosBaseUrl(url);
    if (cleaned.isEmpty) return;
    posBaseUrl = cleaned;
    final Box<dynamic> meta = HiveDatabase.box(HiveBoxes.meta);
    await meta.put(_posMetaKey, cleaned);
  }

  static Future<void> setLanHub(String url) async {
    final String cleaned = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (cleaned.isEmpty) return;
    lanHubUrl = cleaned;
    final Box<dynamic> meta = HiveDatabase.box(HiveBoxes.meta);
    await meta.put(_lanHubMetaKey, cleaned);
  }

  static void clearLanHub() {
    lanHubUrl = null;
    try {
      HiveDatabase.box(HiveBoxes.meta).delete(_lanHubMetaKey);
    } catch (_) {}
  }
}
