/// Pakistan Standard Time is UTC+5 year-round (no DST).
abstract final class PakistanTime {
  static const Duration utcOffset = Duration(hours: 5);

  /// Wall-clock instant in Pakistan for [instant] (defaults to now).
  static DateTime now([DateTime? instant]) {
    final DateTime utc = (instant ?? DateTime.now()).toUtc();
    return utc.add(utcOffset);
  }

  /// Pakistan calendar date as `yyyymmdd`, e.g. `20260831`.
  static int dateKey([DateTime? instant]) {
    final DateTime pkt = now(instant);
    return pkt.year * 10000 + pkt.month * 100 + pkt.day;
  }

  /// Pakistan calendar date as `yyyy-MM-dd`.
  static String dateIso([DateTime? instant]) {
    final DateTime pkt = now(instant);
    final String y = pkt.year.toString().padLeft(4, '0');
    final String m = pkt.month.toString().padLeft(2, '0');
    final String d = pkt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
