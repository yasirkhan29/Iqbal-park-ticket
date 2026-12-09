import 'dart:io' show HttpDate;

import '../services/ticket_sequence_service.dart';
import 'pakistan_time.dart';

/// Blocks sales when this PC's clock was moved to another day.
///
/// Orders take their date from the Windows clock, so changing the PC date
/// back-dated (or forward-dated) entries. The online POS server's HTTP `Date`
/// header is the trusted time; the LAN server PC's is a fallback. Offline,
/// we at least refuse a clock that went backwards since the last sale.
abstract final class TrustedClock {
  /// Allowed drift before we call the PC clock wrong.
  static const Duration maxDrift = Duration(minutes: 15);

  /// Server time older than this is not trusted any more.
  static const Duration _offsetTtl = Duration(hours: 6);

  static const String _lastSeenKey = 'trusted_clock_last_seen_ms';

  static _Offset? _cloud;
  static _Offset? _hub;

  /// Feed the `Date` header of a response from the online POS server.
  static void recordCloudDate(String? httpDate) =>
      _cloud = _parse(httpDate) ?? _cloud;

  /// Feed the `Date` header of a response from the LAN server PC.
  static void recordHubDate(String? httpDate) =>
      _hub = _parse(httpDate) ?? _hub;

  static _Offset? _parse(String? httpDate) {
    if (httpDate == null || httpDate.trim().isEmpty) return null;
    try {
      final DateTime server = HttpDate.parse(httpDate).toUtc();
      final DateTime local = DateTime.now().toUtc();
      return _Offset(server.difference(local), local);
    } catch (_) {
      return null;
    }
  }

  static Duration? get _trustedOffset {
    final DateTime now = DateTime.now().toUtc();
    for (final _Offset? o in <_Offset?>[_cloud, _hub]) {
      if (o == null) continue;
      if (now.difference(o.recordedAt).abs() <= _offsetTtl) return o.offset;
    }
    return null;
  }

  /// Null when a sale may be saved now; otherwise the message to show.
  static String? checkSaleAllowed(TicketSeedStore store, [DateTime? now]) {
    final DateTime local = (now ?? DateTime.now()).toUtc();
    final int localMs = local.millisecondsSinceEpoch;
    final Duration? offset = _trustedOffset;

    if (offset != null) {
      if (offset.abs() > maxDrift) {
        final DateTime server = local.add(offset);
        return 'PC date/time is wrong. Server time is '
            '${PakistanTime.dateIso(server)} '
            '${_hhmm(PakistanTime.now(server))} (Pakistan). '
            'Fix the Windows date/time, then save again.';
      }
      // Server confirms the clock: it is also the new baseline.
      store.writeSeed(_lastSeenKey, localMs);
      return null;
    }

    final int lastSeenMs = store.readSeed(_lastSeenKey, 0);
    if (lastSeenMs > 0 &&
        localMs < lastSeenMs - maxDrift.inMilliseconds) {
      return 'PC date/time was moved back. Entries are allowed only for '
          'today — fix the Windows date/time, or connect to the internet '
          'so the server time can be checked.';
    }
    if (localMs > lastSeenMs) store.writeSeed(_lastSeenKey, localMs);
    return null;
  }

  static String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class _Offset {
  const _Offset(this.offset, this.recordedAt);

  final Duration offset;

  /// Local UTC time when the server time was read.
  final DateTime recordedAt;
}
