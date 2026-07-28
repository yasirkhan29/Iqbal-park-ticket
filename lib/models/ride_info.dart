import 'package:flutter/material.dart';

import 'app_enums.dart';

class RideInfo {
  const RideInfo({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.capacity,
    required this.durationMinutes,
    required this.status,
    required this.accent,
  });

  final String id;
  final String name;
  final String category;
  final double price;
  final int capacity;
  final int durationMinutes;
  final RideStatus status;
  final Color accent;

  RideInfo copyWith({RideStatus? status}) {
    return RideInfo(
      id: id,
      name: name,
      category: category,
      price: price,
      capacity: capacity,
      durationMinutes: durationMinutes,
      status: status ?? this.status,
      accent: accent,
    );
  }
}
