import 'package:flutter/material.dart';

class RideSale {
  const RideSale({
    required this.name,
    required this.amount,
    required this.color,
    required this.max,
  });

  final String name;
  final double amount;
  final Color color;
  final double max;
}
