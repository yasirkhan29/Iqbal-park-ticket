import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../models/printer_config.dart';
import '../utils/formatters.dart';

/// Builds a roll PDF for cable/USB printers (Windows print spooler).
class CableReceiptPdf {
  CableReceiptPdf._();

  static String _rs(double value) => formatReceiptMoney(value);

  static bool is80mm(int paperWidthMm) => paperWidthMm >= 80;

  /// Printable page width for the selected roll.
  ///
  /// 58 mm roll → ~48 mm printable (printer dead-zone).
  /// 80 mm roll → ~72 mm printable (576 dots at 203 dpi).
  static PdfPageFormat formatFor(int paperWidthMm) {
    final bool wide = is80mm(paperWidthMm);
    return PdfPageFormat(
      (wide ? 72 : 48) * PdfPageFormat.mm,
      double.infinity,
      marginAll: (wide ? 2.4 : 1.2) * PdfPageFormat.mm,
    );
  }

  static pw.Widget _kvRight(String left, String right, {required double size}) {
    return pw.Row(
      children: <pw.Widget>[
        pw.Expanded(
          child: pw.Text(
            left,
            style: pw.TextStyle(fontSize: size, fontWeight: pw.FontWeight.bold),
            maxLines: 1,
          ),
        ),
        pw.SizedBox(width: 6),
        pw.Text(
          right,
          style: pw.TextStyle(fontSize: size, fontWeight: pw.FontWeight.bold),
          maxLines: 1,
        ),
      ],
    );
  }

  static pw.Widget _rule(bool wide) {
    return pw.Text(
      wide ? '-' * 42 : '-' * 30,
      textAlign: pw.TextAlign.center,
      style: pw.TextStyle(fontSize: wide ? 9 : 7),
    );
  }

  static pw.Widget _slipBody(ThermalSlip slip, int paperWidthMm) {
    final bool wide = is80mm(paperWidthMm);
    final double titleSize = wide ? 16 : 11;
    final double bodySize = wide ? 11 : 8;
    final double metaSize = wide ? 9 : 7.5;
    final double totalSize = wide ? 13 : 9;

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: <pw.Widget>[
        pw.Text(
          slip.storeName,
          style: pw.TextStyle(
            fontSize: titleSize,
            fontWeight: pw.FontWeight.bold,
          ),
          textAlign: pw.TextAlign.center,
          maxLines: 2,
        ),
        if (slip.address.trim().isNotEmpty)
          pw.Text(
            slip.address.trim(),
            style: pw.TextStyle(fontSize: bodySize),
            textAlign: pw.TextAlign.center,
            maxLines: 2,
          ),
        if (slip.createdAt != null)
          pw.Text(
            'Date: ${formatReceiptDateTime(slip.createdAt!)}',
            style: pw.TextStyle(fontSize: metaSize),
            textAlign: pw.TextAlign.center,
            maxLines: 2,
          ),
        if (slip.tokenNo != null)
          pw.Text(
            'Token No: ${slip.tokenNo}',
            style: pw.TextStyle(
              fontSize: wide ? 11 : 8,
              fontWeight: pw.FontWeight.bold,
            ),
            textAlign: pw.TextAlign.center,
          ),
        _rule(wide),
        _kvRight('Item', 'Total', size: bodySize),
        _rule(wide),
        for (final ThermalSlipLine line in slip.lines) ...<pw.Widget>[
          pw.Text(
            compactSlipTitle(line.title),
            style: pw.TextStyle(fontSize: bodySize),
            maxLines: 2,
          ),
          _kvRight(
            compactSlipQtyPrice(line.unitPrice, line.quantity),
            _rs(line.lineTotal),
            size: bodySize,
          ),
          _rule(wide),
        ],
        _kvRight('Grand Total', _rs(slip.total), size: totalSize),
        pw.SizedBox(height: wide ? 4 : 2),
        pw.Text(
          'No Refund No Exchange',
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: metaSize,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      ],
    );
  }

  static Future<Uint8List> buildSlip({
    required ThermalSlip slip,
    required PrinterConfig config,
  }) =>
      buildBatch(slips: <ThermalSlip>[slip], config: config);

  /// One PDF job with all slips — faster than one spooler call per receipt.
  static Future<Uint8List> buildBatch({
    required List<ThermalSlip> slips,
    required PrinterConfig config,
  }) async {
    final PdfPageFormat format = formatFor(config.paperWidthMm);
    final pw.Document pdf = pw.Document();
    final double extraLeft = config.leftMarginMm * PdfPageFormat.mm;
    final pw.EdgeInsets margin = is80mm(config.paperWidthMm)
        ? pw.EdgeInsets.fromLTRB(4 + extraLeft, 6, 4, 6)
        : pw.EdgeInsets.fromLTRB(2 + extraLeft, 3, 2, 3);
    for (final ThermalSlip slip in slips) {
      pdf.addPage(
        pw.Page(
          pageFormat: format,
          margin: margin,
          build: (pw.Context ctx) => _slipBody(slip, config.paperWidthMm),
        ),
      );
    }
    return pdf.save();
  }
}
