import 'package:flutter_test/flutter_test.dart';
import 'package:parkpass/core/utils/pakistan_time.dart';

void main() {
  test('Pakistan date rolls at 00:00 PKT (19:00 UTC previous day)', () {
    final DateTime beforeMidnightUtc = DateTime.utc(2026, 8, 30, 18, 59);
    final DateTime afterMidnightUtc = DateTime.utc(2026, 8, 30, 19, 0);

    expect(PakistanTime.dateKey(beforeMidnightUtc), 20260830);
    expect(PakistanTime.dateIso(beforeMidnightUtc), '2026-08-30');
    expect(PakistanTime.dateKey(afterMidnightUtc), 20260831);
    expect(PakistanTime.dateIso(afterMidnightUtc), '2026-08-31');
  });
}
