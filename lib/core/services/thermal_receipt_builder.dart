import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';

import '../../models/printer_config.dart';
import '../utils/formatters.dart';

/// Builds ESC/POS bytes for a compact thermal receipt (high-speed batch).
class ThermalReceiptBuilder {
  ThermalReceiptBuilder._();

  static CapabilityProfile? _cachedProfile;

  static Future<CapabilityProfile> _profile() async {
    return _cachedProfile ??= await CapabilityProfile.load();
  }

  static PaperSize paperSizeFor(int widthMm) => PaperSize.mm58;

  /// Font A columns that still fit a 58 mm roll after the printer dead-zone.
  static const int _lineChars = 30;

  static String _fit(String text, int maxChars) {
    final String t = text.trim();
    if (t.length <= maxChars) return t;
    if (maxChars <= 1) return t.substring(0, maxChars);
    return '${t.substring(0, maxChars - 1)}.';
  }

  static String _center(String text, int width) {
    final String t = _fit(text, width);
    final int pad = ((width - t.length) / 2).floor();
    return '${' ' * pad}$t';
  }

  /// Amount stays on the line; the left label shrinks if needed.
  static String _leftRight(String left, String right, int width) {
    final String r = _fit(right, width);
    final int leftMax = width - r.length;
    if (leftMax <= 1) return r.padLeft(width);
    final String l = _fit(left, leftMax);
    return '$l${r.padLeft(width - l.length)}';
  }

  /// One slip — used when building a multi-slip high-speed batch.
  static List<int> buildWithGenerator({
    required ThermalSlip slip,
    required PrinterConfig config,
    required Generator generator,
  }) {
    final List<int> bytes = <int>[];
    const int lineChars = _lineChars;

    bytes.addAll(generator.reset());
    bytes.addAll(
      generator.text(
        _center(slip.storeName, lineChars),
        styles: const PosStyles(
          align: PosAlign.left,
          bold: true,
        ),
      ),
    );

    if (slip.address.trim().isNotEmpty) {
      bytes.addAll(
        generator.text(
          _center(slip.address.trim(), lineChars),
          styles: const PosStyles(align: PosAlign.left),
        ),
      );
    }

    if (slip.createdAt != null) {
      bytes.addAll(
        generator.text(
          _center(
            'Date: ${formatReceiptDateTime(slip.createdAt!)}',
            lineChars,
          ),
          styles: const PosStyles(align: PosAlign.left, bold: true),
        ),
      );
    }
    if (slip.tokenNo != null) {
      bytes.addAll(
        generator.text(
          _center('Token No: ${slip.tokenNo}', lineChars),
          styles: const PosStyles(align: PosAlign.left, bold: true),
        ),
      );
    }

    bytes.addAll(generator.text('-' * lineChars));
    bytes.addAll(
      generator.text(
        _leftRight('Item', 'Total', lineChars),
        styles: const PosStyles(bold: true),
      ),
    );
    bytes.addAll(generator.text('-' * lineChars));

    for (final ThermalSlipLine line in slip.lines) {
      final String amount = formatReceiptMoney(line.lineTotal);
      final String itemLabel = compactSlipTitle(line.title);
      bytes.addAll(generator.text(_fit(itemLabel, lineChars)));
      bytes.addAll(
        generator.text(
          _leftRight(
            compactSlipQtyPrice(line.unitPrice, line.quantity),
            amount,
            lineChars,
          ),
        ),
      );
      bytes.addAll(generator.text('-' * lineChars));
    }

    bytes.addAll(
      generator.text(
        _leftRight(
          'Grand Total',
          formatReceiptMoney(slip.total),
          lineChars,
        ),
        styles: const PosStyles(bold: true),
      ),
    );
    bytes.addAll(generator.text('-' * lineChars));
    bytes.addAll(
      generator.text(
        _center('No Refund No Exchange', lineChars),
        styles: const PosStyles(align: PosAlign.left, bold: true),
      ),
    );
    bytes.addAll(generator.feed(1));
    if (config.autoCut) {
      bytes.addAll(generator.cut());
    } else {
      bytes.addAll(generator.feed(1));
    }
    return bytes;
  }

  static Future<List<int>> build({
    required ThermalSlip slip,
    required PrinterConfig config,
  }) async {
    final Generator generator = Generator(
      paperSizeFor(config.paperWidthMm),
      await _profile(),
    );
    return buildWithGenerator(
      slip: slip,
      config: config,
      generator: generator,
    );
  }

  /// Concatenate all slips into one write for maximum Bluetooth speed.
  static Future<List<int>> buildBatch({
    required List<ThermalSlip> slips,
    required PrinterConfig config,
  }) async {
    final Generator generator = Generator(
      paperSizeFor(config.paperWidthMm),
      await _profile(),
    );
    final List<int> bytes = <int>[];
    for (final ThermalSlip slip in slips) {
      bytes.addAll(
        buildWithGenerator(
          slip: slip,
          config: config,
          generator: generator,
        ),
      );
    }
    return bytes;
  }
}
