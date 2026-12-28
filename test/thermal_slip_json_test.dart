import 'package:flutter_test/flutter_test.dart';
import 'package:parkpass/models/printer_config.dart';

void main() {
  test('slip survives save/load (resume after power cut)', () {
    final ThermalSlip slip = ThermalSlip(
      storeName: 'Iqbal Park Ticket',
      createdAt: DateTime(2026, 12, 28, 16, 5),
      tokenNo: 607,
      total: 50,
      lines: const <ThermalSlipLine>[
        ThermalSlipLine(title: 'Entry Ticket', unitPrice: 50, quantity: 1),
      ],
    );
    final ThermalSlip back = ThermalSlip.fromJson(slip.toJson());
    expect(back.storeName, slip.storeName);
    expect(back.createdAt, slip.createdAt);
    expect(back.tokenNo, 607);
    expect(back.total, 50);
    expect(back.lines.single.title, 'Entry Ticket');
    expect(back.lines.single.lineTotal, 50);
  });

  test('slip without token keeps null token', () {
    const ThermalSlip slip = ThermalSlip(storeName: 'X', total: 0);
    expect(ThermalSlip.fromJson(slip.toJson()).tokenNo, isNull);
  });
}
