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

  String get detail =>
      '${unitPrice.toStringAsFixed(2)} x ${quantity.toStringAsFixed(2)}';
}

String _rs(double value) {
  final String fixed = value.toStringAsFixed(2);
  final List<String> parts = fixed.split('.');
  final String whole = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (Match m) => '${m[1]},',
  );
  return 'Rs $whole.${parts[1]}';
}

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
  });

  final String storeName;
  final String address;
  final DateTime? createdAt;

  /// Slip token number (1, 2, 3…).
  final int? tokenNo;
  final List<CompactReceiptLine> lines;
  final double total;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.black26),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(
          color: Colors.black,
          fontSize: 11,
          height: 1.0,
          fontFamily: 'serif',
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              storeName,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                height: 1.0,
              ),
            ),
            if (address.trim().isNotEmpty)
              Text(
                address.trim(),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, height: 1.0),
              ),
            if (createdAt != null || tokenNo != null)
              Text(
                <String>[
                  if (createdAt != null)
                    'Date: ${formatReceiptDateTime(createdAt!)}',
                  if (tokenNo != null) 'Token No: $tokenNo',
                ].join('  '),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 10, height: 1.0),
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
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${line.title} (${line.detail})',
                      style: const TextStyle(fontSize: 11, height: 1.0),
                    ),
                  ),
                  Text(
                    _rs(line.lineTotal),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      height: 1.0,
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
