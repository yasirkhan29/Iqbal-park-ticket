import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';

/// One product line on a compact thermal POS receipt.
class CompactReceiptLine {
  const CompactReceiptLine({
    required this.title,
    required this.unitPrice,
    required this.quantity,
  });

  final String title;
  final double unitPrice;
  final int quantity;

  double get lineTotal => unitPrice * quantity;

  String get detail => compactSlipQtyPrice(unitPrice, quantity);
}

String _rs(double value) => formatReceiptMoney(value);

/// Compact POS receipt:
/// store → address → Date + Token No → Item/Total → Grand Total → no refund note.
class CompactPosReceipt extends StatelessWidget {
  const CompactPosReceipt({
    super.key,
    required this.storeName,
    required this.total,
    this.address = '',
    this.createdAt,
    this.tokenNo,
    this.lines = const <CompactReceiptLine>[],
    this.paperWidthMm = 58,
  });

  final String storeName;
  final String address;
  final DateTime? createdAt;

  /// Slip token number (1, 2, 3…).
  final int? tokenNo;
  final List<CompactReceiptLine> lines;
  final double total;

  /// 58 or 80 — preview width follows the printer paper setting.
  final int paperWidthMm;

  bool get _wide => paperWidthMm >= 80;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _wide ? 320 : 220,
      padding: EdgeInsets.fromLTRB(_wide ? 8 : 4, 4, _wide ? 8 : 4, 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.black26),
      ),
      child: DefaultTextStyle(
        style: TextStyle(
          color: Colors.black,
          fontSize: _wide ? 13 : 11,
          height: 1.05,
          fontFamily: 'serif',
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              storeName,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: _wide ? 18 : 14,
                height: 1.0,
              ),
            ),
            if (address.trim().isNotEmpty)
              Text(
                address.trim(),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, height: 1.0),
              ),
            if (createdAt != null)
              Text(
                'Date: ${formatReceiptDateTime(createdAt!)}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 10, height: 1.15),
              ),
            if (tokenNo != null)
              Text(
                'Token No: $tokenNo',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 10,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            const _FullDotLine(),
            const Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Item',
                    style: TextStyle(fontWeight: FontWeight.w800, height: 1.0),
                  ),
                ),
                Text(
                  'Total',
                  style: TextStyle(fontWeight: FontWeight.w800, height: 1.0),
                ),
              ],
            ),
            const _FullDotLine(),
            for (final CompactReceiptLine line in lines) ...<Widget>[
              Text(
                compactSlipTitle(line.title),
                style: const TextStyle(fontSize: 11, height: 1.15),
              ),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      line.detail,
                      style: const TextStyle(fontSize: 11, height: 1.15),
                    ),
                  ),
                  Text(
                    _rs(line.lineTotal),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                    ),
                  ),
                ],
              ),
              const _FullDotLine(),
            ],
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Grand Total',
                    style: TextStyle(fontWeight: FontWeight.w800, height: 1.0),
                  ),
                ),
                Text(
                  _rs(total),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                  ),
                ),
              ],
            ),
            const _FullDotLine(),
            const Text(
              'No Refund No Exchange',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 8,
                height: 1.0,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-width dotted separator with a tiny gap above/below text.
class _FullDotLine extends StatelessWidget {
  const _FullDotLine();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 2),
      child: SizedBox(
        width: double.infinity,
        height: 2,
        child: CustomPaint(painter: _DotLinePainter()),
      ),
    );
  }
}

class _DotLinePainter extends CustomPainter {
  const _DotLinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = Colors.black54
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    const double gap = 3.5;
    double x = 0;
    final double y = size.height / 2;
    while (x < size.width) {
      canvas.drawCircle(Offset(x, y), 0.7, paint);
      x += gap;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
