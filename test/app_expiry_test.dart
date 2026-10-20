import 'package:flutter_test/flutter_test.dart';
import 'package:parkpass/core/config/app_expiry.dart';
import 'package:parkpass/core/services/ticket_sequence_service.dart';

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
  test('valid until 23:59 PKT the day before expiry', () {
    // 22 Oct 2026 23:59 PKT = 18:59 UTC.
    expect(
      AppExpiry.isExpired(_MemorySeeds(), DateTime.utc(2026, 10, 22, 18, 59)),
      isFalse,
    );
  });

  test('expired from 00:00 PKT on the expiry date', () {
    // 23 Oct 2026 00:00 PKT = 22 Oct 19:00 UTC.
    expect(
      AppExpiry.isExpired(_MemorySeeds(), DateTime.utc(2026, 10, 22, 19)),
      isTrue,
    );
  });

  test('setting the clock back does not unlock', () {
    final _MemorySeeds store = _MemorySeeds();
    expect(AppExpiry.isExpired(store, DateTime.utc(2026, 10, 24)), isTrue);
    expect(AppExpiry.isExpired(store, DateTime.utc(2026, 10, 1)), isTrue);
  });
}
