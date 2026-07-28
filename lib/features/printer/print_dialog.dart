import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/report_export_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/glass_button.dart';
import '../../core/widgets/glass_feedback.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/order_record.dart';
import '../../models/order_line.dart';
import '../../models/store_settings.dart';
import '../../models/ticket_record.dart';
import '../../providers/store_settings_provider.dart';

/// Shows the tickets that were printed after Place Order.
///
/// Format is driven by live store settings from the backend.
class PrintDialog extends StatelessWidget {
  const PrintDialog({
    super.key,
    required this.order,
  });

  final OrderRecord order;

  @override
  Widget build(BuildContext context) {
    final StoreSettings settings =
        context.watch<StoreSettingsProvider>().settingsOrFallback;
    final ReportDocument receiptDocument = _buildReceiptDocument(settings);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: GlassPane(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760, maxHeight: 680),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(Icons.print, color: Color(0xFF2ED47A)),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Order Placed – Tickets Printed',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text(
                '${settings.storeName} · ${order.orderId} · ${order.tickets.length} tickets · PKR ${order.total.toStringAsFixed(0)}',
              ),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: order.tickets
                        .map(
                          (TicketRecord t) => _TicketReceipt(
                            ticket: t,
                            orderId: order.orderId,
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.end,
                children: <Widget>[
                  GlassButton(
                    label: 'Share',
                    icon: Icons.share_outlined,
                    compact: true,
                    onPressed: () => _shareReceipt(context, receiptDocument),
                  ),
                  GlassButton(
                    label: 'Printer',
                    icon: Icons.print_outlined,
                    compact: true,
                    onPressed: () => _printReceipt(context, receiptDocument),
                  ),
                  GlassButton(
                    label: 'PDF',
                    icon: Icons.picture_as_pdf_outlined,
                    compact: true,
                    onPressed: () => _savePdf(context, receiptDocument),
                  ),
                  GlassButton(
                    label: 'Done',
                    icon: Icons.check,
                    compact: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  ReportDocument _buildReceiptDocument(StoreSettings settings) {
    final List<List<String>> ticketRows = order.tickets
        .map(
          (TicketRecord ticket) => <String>[
            ticket.ticketId,
            ticket.rideName,
            formatShortDate(ticket.date),
            ticket.timeSlot,
            ticket.price.toStringAsFixed(0),
          ],
        )
        .toList();

    final List<List<String>> lineRows = order.lines
        .map(
          (OrderLine line) => <String>[
            line.itemName,
            '${line.quantity}',
            line.unitPrice.toStringAsFixed(0),
            line.lineTotal.toStringAsFixed(0),
          ],
        )
        .toList();

    return ReportDocument(
      title: 'Receipt ${order.orderId}',
      subtitle: '${settings.storeName} · ${formatDateTime(order.createdAt)}',
      storeSettings: settings,
      stats: <ReportStat>[
        ReportStat('Order', order.orderId),
        ReportStat('Tickets', '${order.ticketCount}'),
        ReportStat('Total', 'PKR ${order.total.toStringAsFixed(0)}'),
      ],
      sections: <ReportTableSection>[
        ReportTableSection(
          title: 'Items',
          headers: const <String>['Item', 'Qty', 'Unit', 'Line Total'],
          rows: lineRows,
        ),
        ReportTableSection(
          title: 'Tickets',
          headers: const <String>['Ticket', 'Item', 'Date', 'Time', 'Price'],
          rows: ticketRows,
        ),
      ],
    );
  }

  Future<void> _shareReceipt(
    BuildContext context,
    ReportDocument document,
  ) async {
    try {
      final bool shared = await ReportExportService.shareReport(document);
      if (!context.mounted) return;
      showGlassSnackBar(
        context,
        shared ? 'Receipt shared successfully.' : 'Receipt PDF downloaded.',
      );
    } catch (error) {
      if (!context.mounted) return;
      showGlassSnackBar(context, 'Unable to share receipt: $error', error: true);
    }
  }

  Future<void> _printReceipt(
    BuildContext context,
    ReportDocument document,
  ) async {
    try {
      await ReportExportService.printReport(document);
    } catch (error) {
      if (!context.mounted) return;
      showGlassSnackBar(context, 'Unable to print receipt: $error', error: true);
    }
  }

  Future<void> _savePdf(
    BuildContext context,
    ReportDocument document,
  ) async {
    try {
      final String path = await ReportExportService.savePdf(document);
      if (!context.mounted) return;
      showGlassSnackBar(
        context,
        path.isEmpty ? 'Receipt PDF downloaded.' : 'Receipt PDF saved.',
      );
    } catch (error) {
      if (!context.mounted) return;
      showGlassSnackBar(context, 'Unable to save PDF: $error', error: true);
    }
  }
}

class _TicketReceipt extends StatelessWidget {
  const _TicketReceipt({
    required this.ticket,
    required this.orderId,
  });

  final TicketRecord ticket;
  final String orderId;

  @override
  Widget build(BuildContext context) {
    final StoreSettings settings =
        context.watch<StoreSettingsProvider>().settingsOrFallback;

    return Container(
      width: 220,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black26),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(color: Colors.black, fontSize: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            settings.hasLogo
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      settings.logoUrl,
                      width: 46,
                      height: 46,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _fallbackLogo(),
                    ),
                  )
                : _fallbackLogo(),
            const SizedBox(height: 6),
            Text(
              settings.storeName,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
            ),
            Text(settings.address, textAlign: TextAlign.center),
            if (settings.phone.isNotEmpty) Text(settings.phone, textAlign: TextAlign.center),
            const Divider(color: Colors.black26, height: 12),
            _kv('Ticket', ticket.ticketId),
            _kv('Order', orderId),
            _kv('Item', ticket.rideName),
            _kv('Date', formatShortDate(ticket.date)),
            _kv('Time', ticket.timeSlot),
            const Divider(color: Colors.black26, height: 12),
            Text(
              'PKR ${ticket.price.toStringAsFixed(0)}',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              settings.email.isEmpty ? 'Thank you for visiting!' : settings.email,
              textAlign: TextAlign.center,
              style: const TextStyle(fontStyle: FontStyle.italic),
            ),
            Text('Please keep this receipt safe.', textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Row(
      children: <Widget>[
        Text('$k:', style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(v, textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }

  Widget _fallbackLogo() {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: const Color(0xFFEFF7EE),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.black12),
      ),
      alignment: Alignment.center,
      child: const Icon(Icons.storefront_outlined, color: Color(0xFF2ED47A)),
    );
  }
}
