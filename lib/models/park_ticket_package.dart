import 'package:flutter/material.dart';

class ParkTicketPackage {
  const ParkTicketPackage({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.accent,
    required this.inclusions,
  });

  final String id;
  final String name;
  final String description;
  final double price;
  final Color accent;
  final List<String> inclusions;
}
