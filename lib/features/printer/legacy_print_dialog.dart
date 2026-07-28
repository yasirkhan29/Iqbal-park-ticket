import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/shared_widgets.dart';
import '../../models/app_enums.dart';
import '../../models/booking_record.dart';
import '../../models/ticket_record.dart';
import '../../models/store_settings.dart';
import '../../providers/store_settings_provider.dart';

/// Legacy print dialog used by the older booking / park-tickets screens.
/// New Order flow uses [PrintDialog] which reads from server ticket settings.
class LegacyPrintDialog extends StatelessWidget {
  const LegacyPrintDialog({super.key, required this.booking});

  final BookingRecord booking;

  @override
  Widget build(BuildContext context) {
    final StoreSettings settings =
        context.watch<StoreSettingsProvider>().settingsOrFallback;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: GlassPane(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'Printing Complete',
                      style:
                          TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text(
                '${booking.bookingId} • ${booking.rideName} • ${booking.tickets.length} separate receipts',
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: alpha(Colors.white, 0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: alpha(Colors.white, 0.12)),
                ),
                child: Row(
                  children: <Widget>[
                    _logo(settings),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            settings.storeName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          if (settings.address.isNotEmpty) Text(settings.address),
                          Text(
                            <String>[settings.phone, settings.email]
                                .where((String value) => value.isNotEmpty)
                                .join(' • '),
                            style: TextStyle(
                              color: alpha(Colors.white, 0.7),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ...booking.tickets.map(
                (TicketRecord ticket) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: alpha(Colors.white, 0.05),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: alpha(Colors.white, 0.10)),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(Icons.check_circle,
                            color: Color(0xFF2ED47A)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                ticket.ticketId,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              Text(
                                '${ticket.kind.label} • Visitor ${ticket.visitorNumber} • ${ticket.timeSlot}',
                              ),
                              if (settings.storeName.isNotEmpty)
                                Text(
                                  settings.storeName,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: alpha(Colors.white, 0.65),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Text('PKR ${ticket.price.toStringAsFixed(0)}'),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _logo(StoreSettings settings) {
    if (settings.hasLogo) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          settings.logoUrl,
          width: 48,
          height: 48,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallbackLogo(),
        ),
      );
    }
    return _fallbackLogo();
  }

  Widget _fallbackLogo() {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: alpha(Colors.white, 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(Icons.storefront_outlined, color: Color(0xFF2ED47A)),
    );
  }
}
