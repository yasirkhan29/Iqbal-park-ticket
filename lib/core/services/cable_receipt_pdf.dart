import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../models/printer_config.dart';
import '../utils/formatters.dart';

/// Builds a roll PDF for cable/USB printers (Windows print spooler).
class CableReceiptPdf {
  CableReceiptPdf._();

  static String _rs(double value) => formatReceiptMoney(value);

  /// Printable width that fits a 58 mm ticket roll after printer dead-zones.
  ///
  /// A full 57/80 mm PDF is scaled or shifted by Windows drivers and clips
  /// the right edge (prices / token). Keep both paper settings inside 58 mm.
  static PdfPageFormat formatFor(int paperWidthMm) {
    return PdfPageFormat(
      48 * PdfPageFormat.mm,
      double.infinity,
      marginAll: 1.2 * PdfPageFormat.mm,
    );
  }

  static pw.Widget _kvRight(String left, String right, {double size = 8}) {
    return pw.Row(
      children: <pw.Widget>[
        pw.Expanded(
          child: pw.Text(
            left,
            style: pw.TextStyle(fontSize: size, fontWeight: pw.FontWeight.bold),
            maxLines: 1,
          ),
        ),
        pw.SizedBox(width: 4),
        pw.Text(
          right,
          style: pw.TextStyle(fontSize: size, fontWeight: pw.FontWeight.bold),
          maxLines: 1,
        ),
      ],
    );
  }

  static pw.Widget _slipBody(ThermalSlip slip) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: <pw.Widget>[
        pw.Text(
          slip.storeName,
          style: pw.TextStyle(
            fontSize: 11,
            fontWeight: pw.FontWeight.bold,
          ),
          textAlign: pw.TextAlign.center,
          maxLines: 2,
        ),
        if (slip.address.trim().isNotEmpty)
          pw.Text(
            slip.address.trim(),
            style: const pw.TextStyle(fontSize: 8),
            textAlign: pw.TextAlign.center,
            maxLines: 2,
          ),
        if (slip.createdAt != null)
          pw.Text(
            'Date: ${formatReceiptDateTime(slip.createdAt!)}',
            style: const pw.TextStyle(fontSize: 7.5),
            textAlign: pw.TextAlign.center,
            maxLines: 2,
          ),
        if (slip.tokenNo != null)
          pw.Text(
            'Token No: ${slip.tokenNo}',
            style: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
            ),
            textAlign: pw.TextAlign.center,
          ),
        pw.Text(
          '------------------------------',
          textAlign: pw.TextAlign.center,
          style: const pw.TextStyle(fontSize: 7),
        ),
        _kvRight('Item', 'Total', size: 8),
        pw.Text(
          '------------------------------',
          textAlign: pw.TextAlign.center,
          style: const pw.TextStyle(fontSize: 7),
        ),
        for (final ThermalSlipLine line in slip.lines) ...<pw.Widget>[
          pw.Text(
            compactSlipTitle(line.title),
            style: const pw.TextStyle(fontSize: 8),
            maxLines: 2,
          ),
          _kvRight(
            compactSlipQtyPrice(line.unitPrice, line.quantity),
            _rs(line.lineTotal),
            size: 8,
          ),
          pw.Text(
            '------------------------------',
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 7),
          ),
        ],
        _kvRight('Grand Total', _rs(slip.total), size: 9),
        pw.SizedBox(height: 2),
        pw.Text(
          'No Refund No Exchange',
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: 7.5,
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
    for (final ThermalSlip slip in slips) {
      pdf.addPage(
        pw.Page(
          pageFormat: format,
          margin: const pw.EdgeInsets.fromLTRB(2, 3, 2, 3),
          build: (pw.Context ctx) => _slipBody(slip),
        ),
      );
    }
    return pdf.save();
  }
}
