import 'dart:typed_data';

import 'package:excel/excel.dart' as xls;
import 'package:file_saver/file_saver.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/store_settings.dart';
import '../../models/ticket_record.dart';

/// A single key/value figure shown at the top of an exported report.
class ReportStat {
  const ReportStat(this.label, this.value);

  final String label;
  final String value;
}

/// One tabular section of a report (e.g. "Orders" or "By Item").
class ReportTableSection {
  const ReportTableSection({
    required this.title,
    required this.headers,
    required this.rows,
  });

  final String title;
  final List<String> headers;
  final List<List<String>> rows;
}

/// Platform-independent description of a report that can be rendered to
/// PDF or Excel, printed, downloaded or shared.
class ReportDocument {
  ReportDocument({
    required this.title,
    required this.subtitle,
    this.description = '',
    this.stats = const <ReportStat>[],
    this.sections = const <ReportTableSection>[],
    this.storeSettings,
    DateTime? generatedAt,
  }) : generatedAt = generatedAt ?? DateTime.now();

  final String title;
  final String subtitle;

  /// Free-form description added by the user (shown on PDF / Excel).
  final String description;
  final List<ReportStat> stats;
  final List<ReportTableSection> sections;
  final StoreSettings? storeSettings;
  final DateTime generatedAt;

  ReportDocument copyWith({
    String? title,
    String? subtitle,
    String? description,
    List<ReportStat>? stats,
    List<ReportTableSection>? sections,
    StoreSettings? storeSettings,
  }) {
    return ReportDocument(
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      description: description ?? this.description,
      stats: stats ?? this.stats,
      sections: sections ?? this.sections,
      storeSettings: storeSettings ?? this.storeSettings,
      generatedAt: generatedAt,
    );
  }

  String get fileName {
    final String base = title
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final String stamp =
        '${generatedAt.year}${generatedAt.month.toString().padLeft(2, '0')}${generatedAt.day.toString().padLeft(2, '0')}_'
        '${generatedAt.hour.toString().padLeft(2, '0')}${generatedAt.minute.toString().padLeft(2, '0')}';
    return '${base}_$stamp';
  }
}

/// Renders [ReportDocument]s to PDF / Excel and handles print, download and
/// share on both Windows (desktop) and web.
class ReportExportService {
  ReportExportService._();

  static const PdfColor _accent = PdfColor.fromInt(0xFF1B5E20);

  // --- PDF ----------------------------------------------------------------
  static Future<Uint8List> buildPdfBytes(ReportDocument doc) async {
    final pw.Document pdf = pw.Document();
    final StoreSettings? store = doc.storeSettings;
    final pw.MemoryImage? logo = await _loadLogo(store?.logoUrl);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        footer: (pw.Context ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
          ),
        ),
        build: (pw.Context ctx) {
          return <pw.Widget>[
            if (store != null)
              pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 12),
                padding: const pw.EdgeInsets.only(bottom: 12),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(color: PdfColors.grey300),
                  ),
                ),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: <pw.Widget>[
                    if (logo != null)
                      pw.Container(
                        width: 54,
                        height: 54,
                        margin: const pw.EdgeInsets.only(right: 12),
                        child: pw.Image(logo, fit: pw.BoxFit.contain),
                      ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: <pw.Widget>[
                          pw.Text(
                            store.storeName,
                            style: pw.TextStyle(
                              fontSize: 16,
                              fontWeight: pw.FontWeight.bold,
                              color: _accent,
                            ),
                          ),
                          if (store.address.isNotEmpty)
                            pw.Text(
                              store.address,
                              style: const pw.TextStyle(
                                fontSize: 9,
                                color: PdfColors.grey700,
                              ),
                            ),
                          if (store.phone.isNotEmpty || store.email.isNotEmpty)
                            pw.Text(
                              <String>[store.phone, store.email]
                                  .where((String value) => value.isNotEmpty)
                                  .join('  |  '),
                              style: const pw.TextStyle(
                                fontSize: 9,
                                color: PdfColors.grey700,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            pw.Text(doc.title,
                style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                    color: _accent)),
            pw.SizedBox(height: 2),
            pw.Text(doc.subtitle,
                style: const pw.TextStyle(
                    fontSize: 11, color: PdfColors.grey700)),
            if (doc.description.trim().isNotEmpty) ...<pw.Widget>[
              pw.SizedBox(height: 4),
              pw.Text(
                'Description: ${doc.description.trim()}',
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.grey800,
                ),
              ),
            ],
            pw.Text(
              'Generated: ${_formatDateTime(doc.generatedAt)}',
              style:
                  const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
            pw.SizedBox(height: 10),
            if (doc.stats.isNotEmpty)
              pw.Wrap(
                spacing: 8,
                runSpacing: 8,
                children: doc.stats
                    .map(
                      (ReportStat s) => pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(color: PdfColors.grey400),
                          borderRadius: pw.BorderRadius.circular(6),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: <pw.Widget>[
                            pw.Text(s.label,
                                style: const pw.TextStyle(
                                    fontSize: 8,
                                    color: PdfColors.grey600)),
                            pw.Text(s.value,
                                style: pw.TextStyle(
                                    fontSize: 12,
                                    fontWeight: pw.FontWeight.bold)),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            for (final ReportTableSection section in doc.sections) ...<pw.Widget>[
              pw.SizedBox(height: 14),
              pw.Text(section.title,
                  style: pw.TextStyle(
                      fontSize: 14, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 6),
              if (section.rows.isEmpty)
                pw.Text('No data.',
                    style: const pw.TextStyle(
                        fontSize: 10, color: PdfColors.grey600))
              else
                pw.TableHelper.fromTextArray(
                  headers: section.headers,
                  data: section.rows,
                  headerStyle: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white),
                  headerDecoration: const pw.BoxDecoration(color: _accent),
                  cellStyle: const pw.TextStyle(fontSize: 9),
                  cellPadding: const pw.EdgeInsets.symmetric(
                      horizontal: 5, vertical: 3),
                  oddRowDecoration:
                      const pw.BoxDecoration(color: PdfColors.grey100),
                  border: pw.TableBorder.all(color: PdfColors.grey400),
                ),
            ],
          ];
        },
      ),
    );

    return pdf.save();
  }

  // --- Excel ----------------------------------------------------------------
  static Uint8List buildExcelBytes(ReportDocument doc) {
    final xls.Excel excel = xls.Excel.createExcel();
    final String defaultSheet = excel.getDefaultSheet() ?? 'Sheet1';

    final xls.Sheet overview = excel['Overview'];
    if (doc.storeSettings != null) {
      final StoreSettings store = doc.storeSettings!;
      overview.appendRow(<xls.CellValue?>[xls.TextCellValue(store.storeName)]);
      if (store.address.isNotEmpty) {
        overview.appendRow(<xls.CellValue?>[xls.TextCellValue(store.address)]);
      }
      if (store.phone.isNotEmpty || store.email.isNotEmpty) {
        overview.appendRow(<xls.CellValue?>[
          xls.TextCellValue(
            <String>[store.phone, store.email]
                .where((String value) => value.isNotEmpty)
                .join(' | '),
          ),
        ]);
      }
      if (store.logoUrl.isNotEmpty) {
        overview.appendRow(<xls.CellValue?>[
          xls.TextCellValue('Logo'),
          xls.TextCellValue(store.logoUrl),
        ]);
      }
      overview.appendRow(<xls.CellValue?>[]);
    }
    overview.appendRow(<xls.CellValue?>[xls.TextCellValue(doc.title)]);
    overview.appendRow(<xls.CellValue?>[xls.TextCellValue(doc.subtitle)]);
    if (doc.description.trim().isNotEmpty) {
      overview.appendRow(<xls.CellValue?>[
        xls.TextCellValue('Description'),
        xls.TextCellValue(doc.description.trim()),
      ]);
    }
    overview.appendRow(<xls.CellValue?>[
      xls.TextCellValue('Generated: ${_formatDateTime(doc.generatedAt)}')
    ]);
    overview.appendRow(<xls.CellValue?>[]);
    for (final ReportStat s in doc.stats) {
      overview.appendRow(<xls.CellValue?>[
        xls.TextCellValue(s.label),
        xls.TextCellValue(s.value),
      ]);
    }

    final Set<String> usedNames = <String>{'Overview'};
    for (final ReportTableSection section in doc.sections) {
      final xls.Sheet sheet = excel[_sheetName(section.title, usedNames)];
      sheet.appendRow(section.headers
          .map((String h) => xls.TextCellValue(h) as xls.CellValue?)
          .toList());
      for (final List<String> row in section.rows) {
        sheet.appendRow(row
            .map((String c) => xls.TextCellValue(c) as xls.CellValue?)
            .toList());
      }
    }

    excel.delete(defaultSheet);
    return Uint8List.fromList(excel.encode() ?? <int>[]);
  }

  static String _sheetName(String title, Set<String> used) {
    String name = title.replaceAll(RegExp(r'[\[\]\*\?:/\\]'), ' ').trim();
    if (name.length > 28) name = name.substring(0, 28);
    if (name.isEmpty) name = 'Sheet';
    String candidate = name;
    int i = 2;
    while (used.contains(candidate)) {
      candidate = '$name ($i)';
      i++;
    }
    used.add(candidate);
    return candidate;
  }

  // --- Actions --------------------------------------------------------------
  static Future<void> printReport(ReportDocument doc) async {
    final Uint8List bytes = await buildPdfBytes(doc);
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => bytes,
      name: doc.fileName,
    );
  }

  /// Compact thermal slips — detail rows + Total only (no logo / subtotal).
  static Future<void> printTicketSlips({
    required StoreSettings settings,
    required String orderId,
    required List<TicketRecord> tickets,
    String branchName = '',
    DateTime? createdAt,
  }) async {
    final List<TicketRecord> ordered = List<TicketRecord>.of(tickets)
      ..sort((TicketRecord a, TicketRecord b) {
        if (a.sequenceNo != 0 && b.sequenceNo != 0) {
          return a.sequenceNo.compareTo(b.sequenceNo);
        }
        return a.ticketId.compareTo(b.ticketId);
      });
    final String branch =
        branchName.trim().isEmpty ? '—' : branchName.trim();

    final pw.Document pdf = pw.Document();
    for (final TicketRecord ticket in ordered) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.roll80,
          margin: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          build: (pw.Context ctx) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: <pw.Widget>[
                pw.Text(
                  settings.storeName,
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
                if (settings.address.trim().isNotEmpty)
                  pw.Text(
                    settings.address.trim(),
                    style: const pw.TextStyle(fontSize: 8),
                    textAlign: pw.TextAlign.center,
                  ),
                pw.SizedBox(height: 2),
                pw.Text(
                  '------------------------------',
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 8),
                ),
                _compactKv('Branch', branch),
                _compactKv('Ticket', ticket.ticketId),
                _compactKv('Order', orderId),
                _compactKv('Item', ticket.rideName),
                _compactKv('Date', _formatTokenDate(ticket.date)),
                _compactKv('Time', ticket.timeSlot),
                if (ticket.sequenceNo > 0)
                  _compactKv('Seq', '${ticket.sequenceNo}'),
                pw.Text(
                  '------------------------------',
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 8),
                ),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: <pw.Widget>[
                    pw.Text(
                      'Total',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'PKR ${ticket.price.toStringAsFixed(0)}',
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      );
    }

    final Uint8List bytes = await pdf.save();
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => bytes,
      name: 'receipt_$orderId',
    );
  }

  static pw.Widget _compactKv(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 1),
      child: pw.Row(
        children: <pw.Widget>[
          pw.SizedBox(
            width: 42,
            child: pw.Text(
              label,
              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: const pw.TextStyle(fontSize: 8),
              textAlign: pw.TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  static String _formatTokenDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-${date.year}';
  }

  /// Saves the PDF. On web this triggers a browser download; on Windows it
  /// saves to the Downloads folder. Returns the saved path (empty on web).
  static Future<String> savePdf(ReportDocument doc) async {
    final Uint8List bytes = await buildPdfBytes(doc);
    return FileSaver.instance.saveFile(
      name: doc.fileName,
      bytes: bytes,
      ext: 'pdf',
      mimeType: MimeType.pdf,
    );
  }

  /// Saves the Excel workbook (browser download on web, Downloads on Windows).
  static Future<String> saveExcel(ReportDocument doc) async {
    final Uint8List bytes = buildExcelBytes(doc);
    return FileSaver.instance.saveFile(
      name: doc.fileName,
      bytes: bytes,
      ext: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }

  /// Shares the report PDF via the platform share sheet.
  ///
  /// Falls back to a plain download when sharing is not supported (e.g. some
  /// desktop browsers). Returns true if the share sheet was used, false when
  /// it fell back to a download.
  static Future<bool> shareReport(ReportDocument doc) async {
    final Uint8List bytes = await buildPdfBytes(doc);
    final XFile file = XFile.fromData(
      bytes,
      mimeType: 'application/pdf',
      name: '${doc.fileName}.pdf',
    );
    try {
      final ShareResult result = await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[file],
          fileNameOverrides: <String>['${doc.fileName}.pdf'],
          subject: doc.title,
          text: '${doc.title} · ${doc.subtitle}',
        ),
      );
      if (result.status == ShareResultStatus.unavailable) {
        await savePdf(doc);
        return false;
      }
      return true;
    } on Exception {
      // Sharing not available on this platform/browser – download instead.
      await savePdf(doc);
      return false;
    }
  }

  static String _formatDateTime(DateTime d) {
    final String hour =
        (d.hour % 12 == 0 ? 12 : d.hour % 12).toString().padLeft(2, '0');
    final String suffix = d.hour >= 12 ? 'PM' : 'AM';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} '
        '$hour:${d.minute.toString().padLeft(2, '0')} $suffix';
  }

  static Future<pw.MemoryImage?> _loadLogo(String? logoUrl) async {
    if (logoUrl == null || logoUrl.isEmpty) return null;
    try {
      final image = await networkImage(logoUrl);
      return image as pw.MemoryImage;
    } catch (_) {
      return null;
    }
  }
}
