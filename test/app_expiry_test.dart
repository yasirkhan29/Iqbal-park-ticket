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
  const String? skipDated =
      AppExpiry.enabled ? null : 'Expiry disabled (lifetime build)';

  test('lifetime build never expires', () {
    expect(
      AppExpiry.isExpired(_MemorySeeds(), DateTime.utc(2099, 1, 1)),
      isFalse,
    );
  }, skip: AppExpiry.enabled ? 'Expiry enabled' : null);

  test('valid until 23:59 PKT the day before expiry', skip: skipDated, () {
    // 11 Nov 2026 23:59 PKT = 18:59 UTC.
    expect(
      AppExpiry.isExpired(_MemorySeeds(), DateTime.utc(2026, 11, 11, 18, 59)),
      isFalse,
    );
  });

  test('expired from 00:00 PKT on the expiry date', skip: skipDated, () {
    // 12 Nov 2026 00:00 PKT = 11 Nov 19:00 UTC.
    expect(
      AppExpiry.isExpired(_MemorySeeds(), DateTime.utc(2026, 11, 11, 19)),
      isTrue,
    );
  });

  test('setting the clock back does not unlock', skip: skipDated, () {
    final _MemorySeeds store = _MemorySeeds();
    expect(AppExpiry.isExpired(store, DateTime.utc(2026, 11, 13)), isTrue);
    expect(AppExpiry.isExpired(store, DateTime.utc(2026, 10, 1)), isTrue);
  });
}
