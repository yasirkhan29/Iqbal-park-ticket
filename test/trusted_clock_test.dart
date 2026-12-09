import 'dart:io' show HttpDate;

import 'package:flutter_test/flutter_test.dart';
import 'package:parkpass/core/services/ticket_sequence_service.dart';
import 'package:parkpass/core/utils/trusted_clock.dart';

class _MemorySeeds implements TicketSeedStore {
  final Map<String, int> values = <String, int>{};

  @override
  int readSeed(String key, int fallback) => values[key] ?? fallback;

  @override
  Future<void> writeSeed(String key, int value) async {
    values[key] = value;
  }
}

void main() {
  test('offline: clock moved back a day is blocked', () {
    final _MemorySeeds store = _MemorySeeds();
    final DateTime today = DateTime.utc(2026, 11, 29, 10);
    expect(TrustedClock.checkSaleAllowed(store, today), isNull);
    expect(
      TrustedClock.checkSaleAllowed(
        store,
        today.subtract(const Duration(days: 1)),
      ),
      isNotNull,
    );
  });

  test('offline: normal forward time is allowed', () {
    final _MemorySeeds store = _MemorySeeds();
    final DateTime t = DateTime.utc(2026, 11, 29, 10);
    expect(TrustedClock.checkSaleAllowed(store, t), isNull);
    expect(
      TrustedClock.checkSaleAllowed(store, t.add(const Duration(hours: 2))),
      isNull,
    );
  });

  test('server says PC is a day off: blocked', () {
    TrustedClock.recordCloudDate(
      HttpDate.format(DateTime.now().toUtc().add(const Duration(days: 1))),
    );
    expect(TrustedClock.checkSaleAllowed(_MemorySeeds()), isNotNull);
  });

  test('server agrees with PC: allowed and resets the baseline', () {
    TrustedClock.recordCloudDate(HttpDate.format(DateTime.now().toUtc()));
    final _MemorySeeds store = _MemorySeeds();
    // A stale future baseline (PC was ahead earlier) no longer blocks.
    store.values['trusted_clock_last_seen_ms'] = DateTime.now()
        .toUtc()
        .add(const Duration(days: 2))
        .millisecondsSinceEpoch;
    expect(TrustedClock.checkSaleAllowed(store), isNull);
  });
}
