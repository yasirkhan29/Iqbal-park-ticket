import 'package:flutter/material.dart';

import '../../core/widgets/glass_button.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../models/ticket_record.dart';
import '../../models/verification_result.dart';
import '../../providers/app_controller.dart';
import '../reports/report_layout.dart';

class VerifyScreen extends StatefulWidget {
  const VerifyScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen> {
  final TextEditingController _controller = TextEditingController();
  VerificationResult? _result;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _verify([String? id]) {
    final String ticketId = (id ?? _controller.text).trim();
    if (ticketId.isEmpty) return;
    _controller.text = ticketId;
    setState(() {
      _result = widget.controller.verifyTicket(ticketId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<TicketRecord> recentTickets = widget.controller.bookings
        .expand((booking) => booking.tickets)
        .take(8)
        .toList();

    return ReportPageBody(
      children: <Widget>[
        const ReportPageHeader(
          title: 'Ticket Verification',
          subtitle: 'Validate ticket entry and update visitor usage status.',
          icon: Icons.qr_code_scanner_outlined,
        ),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints c) {
            final bool stacked = c.maxWidth < 980;
            final Widget scan = ReportCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const ReportSectionTitle(
                    title: 'Scan / Search',
                    subtitle: 'Enter a ticket ID or pick from recent tickets.',
                  ),
                  const SizedBox(height: 14),
                  GlassTextField(
                    controller: _controller,
                    label: 'Ticket ID',
                    icon: Icons.qr_code_scanner_outlined,
                  ),
                  const SizedBox(height: 12),
                  GlassButton(
                    label: 'Verify Ticket',
                    icon: Icons.verified_outlined,
                    expand: true,
                    height: 46,
                    onPressed: _verify,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Recent Tickets',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  if (recentTickets.isEmpty)
                    const Text(
                      'No recent tickets yet.',
                      style: TextStyle(color: Color(0xB3FFFFFF)),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: recentTickets.map((TicketRecord ticket) {
                        return ActionChip(
                          avatar: const Icon(Icons.confirmation_number_outlined,
                              size: 16),
                          label: Text(ticket.ticketId),
                          onPressed: () => _verify(ticket.ticketId),
                        );
                      }).toList(),
                    ),
                ],
              ),
            );

            final Widget result = ReportCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: _result == null
                  ? const ReportEmptyState(
                      message: 'Verification status will appear here.',
                      icon: Icons.fact_check_outlined,
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const ReportSectionTitle(
                          title: 'Result',
                          subtitle: 'Latest ticket verification outcome',
                        ),
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: alpha(_result!.color, 0.12),
                            border: Border.all(
                              color: alpha(_result!.color, 0.35),
                            ),
                          ),
                          child: Text(
                            _result!.title,
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: _result!.color,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _result!.message,
                          style: const TextStyle(height: 1.4),
                        ),
                        if (_result!.ticket != null) ...<Widget>[
                          const SizedBox(height: 16),
                          InfoPill(
                            icon: Icons.confirmation_number_outlined,
                            label: _result!.ticket!.ticketId,
                          ),
                          const SizedBox(height: 8),
                          InfoPill(
                            icon: Icons.park_outlined,
                            label: _result!.ticket!.rideName,
                          ),
                          const SizedBox(height: 8),
                          InfoPill(
                            icon: Icons.groups_2_outlined,
                            label:
                                'Visitor ${_result!.ticket!.visitorNumber}',
                          ),
                        ],
                      ],
                    ),
            );

            if (stacked) {
              return Column(
                children: <Widget>[
                  scan,
                  const SizedBox(height: 14),
                  result,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: scan),
                const SizedBox(width: 14),
                Expanded(child: result),
              ],
            );
          },
        ),
      ],
    );
  }
}
