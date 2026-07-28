import 'package:flutter/material.dart';

/// Read-only category (comes from server).
class ItemCategory {
  const ItemCategory({
    required this.id,
    required this.name,
    required this.accent,
  });

  final String id;
  final String name;
  final Color accent;
}
