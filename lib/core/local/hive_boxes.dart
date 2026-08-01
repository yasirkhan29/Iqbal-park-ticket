/// Named Hive boxes used as the local source of truth.
abstract final class HiveBoxes {
  static const String orders = 'orders';
  static const String bookings = 'bookings';
  static const String rides = 'rides';
  static const String closings = 'closings';
  static const String reports = 'reports';
  static const String foodMenu = 'food_menu';
  static const String users = 'users_cache';
  static const String settings = 'settings_cache';
  static const String syncOutbox = 'sync_outbox';
  static const String meta = 'meta';
  static const String branches = 'branches';
  static const String items = 'items';
}
