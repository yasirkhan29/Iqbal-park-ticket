import '../services/ticket_sequence_service.dart';
import '../utils/pakistan_time.dart';

/// Build expiry. From 00:00 Pakistan time on this date the app logs out and
/// login is blocked. To extend, change the date below and ship a new build.
abstract final class AppExpiry {
  /// false = lifetime build (never expires). Set true to enforce the date.
  static const bool enabled = false;

  static const int year = 2026;
  static const int month = 11;
  static const int day = 12;

  static const String _lastSeenKey = 'app_expiry_last_seen_ms';

  /// Expiry instant (midnight PKT on [year]-[month]-[day]) in UTC.
  static DateTime get expiresAtUtc =>
      DateTime.utc(year, month, day).subtract(PakistanTime.utcOffset);

  static String get expiryLabel =>
      '${day.toString().padLeft(2, '0')}-${month.toString().padLeft(2, '0')}-$year';

  /// True once the expiry date is reached. Also remembers the latest clock
  /// time seen on this PC, so setting the Windows date back does not unlock.
  static bool isExpired(TicketSeedStore store, [DateTime? now]) {
    if (!enabled) return false;
    final int nowMs = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    final int lastSeenMs = store.readSeed(_lastSeenKey, 0);
    final int effectiveMs = nowMs > lastSeenMs ? nowMs : lastSeenMs;
    if (nowMs > lastSeenMs) {
      store.writeSeed(_lastSeenKey, nowMs);
    }
    return effectiveMs >= expiresAtUtc.millisecondsSinceEpoch;
  }
}
