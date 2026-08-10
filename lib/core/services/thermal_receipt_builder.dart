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

  static PaperSize paperSizeFor(int widthMm) =>
      widthMm <= 58 ? PaperSize.mm58 : PaperSize.mm80;

  /// Max printable chars for the configured roll (keeps a 1-char margin).
  static int _charsPerLine(int widthMm) => widthMm <= 58 ? 31 : 47;

  static String _fit(String text, int maxChars) {
    final String t = text.trim();
    if (t.length <= maxChars) return t;
    if (maxChars <= 1) return t.substring(0, maxChars);
    return '${t.substring(0, maxChars - 1)}.';
  }

  /// One slip — used when building a multi-slip high-speed batch.
  static List<int> buildWithGenerator({
    required ThermalSlip slip,
    required PrinterConfig config,
    required Generator generator,
  }) {
    final List<int> bytes = <int>[];
    final int lineChars = _charsPerLine(config.paperWidthMm);
    // Amount column needs room for e.g. `Rs 10,000` — use half the line.
    const int amountCols = 5;
    const int itemCols = 7;
    final int amountChars = (lineChars * amountCols / 12).floor();
    final int itemChars = lineChars - amountChars;

    bytes.addAll(generator.reset());
    bytes.addAll(
      generator.text(
        _fit(slip.storeName, lineChars),
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
          // Keep normal width so the line matches 58/80 mm paper.
          width: PosTextSize.size1,
        ),
      ),
    );

    if (slip.address.trim().isNotEmpty) {
      bytes.addAll(
        generator.text(
          _fit(slip.address.trim(), lineChars),
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    }

    final List<String> meta = <String>[];
    if (slip.createdAt != null) {
      meta.add('Date: ${formatReceiptDateTime(slip.createdAt!)}');
    }
    if (slip.tokenNo != null) {
      meta.add('Token No: ${slip.tokenNo}');
    }
    if (meta.isNotEmpty) {
      bytes.addAll(
        generator.text(
          _fit(meta.join('  '), lineChars),
          styles: const PosStyles(align: PosAlign.center, bold: true),
        ),
      );
    }

    bytes.addAll(generator.hr(ch: '-'));
    bytes.addAll(
      generator.row(<PosColumn>[
        PosColumn(
          text: 'Item',
          width: itemCols,
          styles: const PosStyles(bold: true),
        ),
        PosColumn(
          text: 'Total',
          width: amountCols,
          styles: const PosStyles(align: PosAlign.right, bold: true),
        ),
      ]),
    );
    bytes.addAll(generator.hr(ch: '-'));

    for (final ThermalSlipLine line in slip.lines) {
      final String amount = formatReceiptMoney(line.lineTotal);
      final String itemLabel = '${line.title} (${line.detail})';
      // Item on its own line(s) so the amount is never clipped.
      bytes.addAll(generator.text(_fit(itemLabel, lineChars)));
      bytes.addAll(
        generator.text(
          _fit(amount, amountChars.clamp(8, lineChars)),
          styles: const PosStyles(align: PosAlign.right, bold: true),
        ),
      );
      bytes.addAll(generator.hr(ch: '-'));
    }

    bytes.addAll(
      generator.row(<PosColumn>[
        PosColumn(
          text: _fit('Grand Total', itemChars),
          width: itemCols,
          styles: const PosStyles(bold: true),
        ),
        PosColumn(
          text: _fit(formatReceiptMoney(slip.total), amountChars),
          width: amountCols,
          styles: const PosStyles(align: PosAlign.right, bold: true),
        ),
      ]),
    );
    bytes.addAll(generator.hr(ch: '-'));
    bytes.addAll(
      generator.text(
        'No Refund No Exchange',
        styles: const PosStyles(align: PosAlign.center, bold: true),
      ),
    );
    // Minimal feed for higher print speed.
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
