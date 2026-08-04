import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../models/printer_config.dart';
import '../utils/formatters.dart';

/// Builds a roll PDF for cable/USB printers (Windows print spooler).
class CableReceiptPdf {
  CableReceiptPdf._();

  static String _rs(double value) {
    final String fixed = value.toStringAsFixed(2);
    final List<String> parts = fixed.split('.');
    final String whole = parts[0].replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    return 'Rs $whole.${parts[1]}';
  }

  static PdfPageFormat formatFor(int paperWidthMm) =>
      paperWidthMm <= 58 ? PdfPageFormat.roll57 : PdfPageFormat.roll80;

  static pw.Widget _slipBody(ThermalSlip slip) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: <pw.Widget>[
        pw.Text(
          slip.storeName,
          style: pw.TextStyle(
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
          ),
          textAlign: pw.TextAlign.center,
        ),
        if (slip.address.trim().isNotEmpty)
          pw.Text(
            slip.address.trim(),
            style: const pw.TextStyle(fontSize: 9),
            textAlign: pw.TextAlign.center,
          ),
        if (slip.createdAt != null || slip.tokenNo != null)
          pw.Text(
            <String>[
              if (slip.createdAt != null)
                'Date: ${formatReceiptDateTime(slip.createdAt!)}',
              if (slip.tokenNo != null) 'Token No: ${slip.tokenNo}',
            ].join('  '),
            style: const pw.TextStyle(fontSize: 8),
            textAlign: pw.TextAlign.center,
          ),
        pw.Text(
          '--------------------------------',
          textAlign: pw.TextAlign.center,
          style: const pw.TextStyle(fontSize: 8),
        ),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: <pw.Widget>[
            pw.Text(
              'Item',
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              'Total',
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
        pw.Text(
          '--------------------------------',
          textAlign: pw.TextAlign.center,
          style: const pw.TextStyle(fontSize: 8),
        ),
        for (final ThermalSlipLine line in slip.lines) ...<pw.Widget>[
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
              pw.Expanded(
                child: pw.Text(
                  '${line.title} (${line.detail})',
                  style: const pw.TextStyle(fontSize: 8),
                ),
              ),
              pw.Text(
                _rs(line.lineTotal),
                style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
          pw.Text(
            '--------------------------------',
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 8),
          ),
        ],
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: <pw.Widget>[
            pw.Text(
              'Grand Total',
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              _rs(slip.total),
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          'No Refund No Exchange',
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: 8,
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
          margin: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          build: (pw.Context ctx) => _slipBody(slip),
        ),
      );
    }
    return pdf.save();
  }
}
