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

  static String _rs(double value) {
    final String fixed = value.toStringAsFixed(2);
    final List<String> parts = fixed.split('.');
    final String whole = parts[0].replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    return 'Rs $whole.${parts[1]}';
  }

  static PaperSize paperSizeFor(int widthMm) =>
      widthMm <= 58 ? PaperSize.mm58 : PaperSize.mm80;

  /// One slip — used when building a multi-slip high-speed batch.
  static List<int> buildWithGenerator({
    required ThermalSlip slip,
    required PrinterConfig config,
    required Generator generator,
  }) {
    final List<int> bytes = <int>[];

    bytes.addAll(generator.reset());
    bytes.addAll(
      generator.text(
        slip.storeName,
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size2,
        ),
      ),
    );

    if (slip.address.trim().isNotEmpty) {
      bytes.addAll(
        generator.text(
          slip.address.trim(),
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
          meta.join('  '),
          styles: const PosStyles(align: PosAlign.center, bold: true),
        ),
      );
    }

    bytes.addAll(generator.hr(ch: '.'));
    bytes.addAll(
      generator.row(<PosColumn>[
        PosColumn(
          text: 'Item',
          width: 8,
          styles: const PosStyles(bold: true),
        ),
        PosColumn(
          text: 'Total',
          width: 4,
          styles: const PosStyles(align: PosAlign.right, bold: true),
        ),
      ]),
    );
    bytes.addAll(generator.hr(ch: '.'));

    for (final ThermalSlipLine line in slip.lines) {
      bytes.addAll(
        generator.row(<PosColumn>[
          PosColumn(
            text: '${line.title} (${line.detail})',
            width: 8,
          ),
          PosColumn(
            text: _rs(line.lineTotal),
            width: 4,
            styles: const PosStyles(align: PosAlign.right, bold: true),
          ),
        ]),
      );
      bytes.addAll(generator.hr(ch: '.'));
    }

    bytes.addAll(
      generator.row(<PosColumn>[
        PosColumn(
          text: 'Grand Total',
          width: 8,
          styles: const PosStyles(bold: true),
        ),
        PosColumn(
          text: _rs(slip.total),
          width: 4,
          styles: const PosStyles(align: PosAlign.right, bold: true),
        ),
      ]),
    );
    bytes.addAll(generator.hr(ch: '.'));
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
