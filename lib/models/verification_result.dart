import 'package:flutter/material.dart';

import 'ticket_record.dart';

class VerificationResult {
  const VerificationResult({
    required this.title,
    required this.message,
    required this.color,
    this.ticket,
  });

  final String title;
  final String message;
  final Color color;
  final TicketRecord? ticket;
}
