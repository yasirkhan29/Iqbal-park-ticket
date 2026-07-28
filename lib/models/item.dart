import 'package:flutter/material.dart';

/// Read-only catalog item (comes from server).
class Item {
  const Item({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.price,
    required this.accent,
    this.imageUrl = '',
    this.isActive = true,
  });

  final String id;
  final String name;
  final String categoryId;
  final double price;
  final Color accent;
  final String imageUrl;
  final bool isActive;
}
