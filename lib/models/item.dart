import 'package:flutter/material.dart';

/// Catalog item. [ownerId] scopes the item to the user who created it.
class Item {
  const Item({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.price,
    required this.accent,
    this.imageUrl = '',
    this.isActive = true,
    this.ownerId = '',
  });

  final String id;
  final String name;
  final String categoryId;
  final double price;
  final Color accent;
  final String imageUrl;
  final bool isActive;

  /// Staff user id that owns this item. Empty = legacy/shared seed.
  final String ownerId;

  Item copyWith({
    String? id,
    String? name,
    String? categoryId,
    double? price,
    Color? accent,
    String? imageUrl,
    bool? isActive,
    String? ownerId,
  }) {
    return Item(
      id: id ?? this.id,
      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,
      price: price ?? this.price,
      accent: accent ?? this.accent,
      imageUrl: imageUrl ?? this.imageUrl,
      isActive: isActive ?? this.isActive,
      ownerId: ownerId ?? this.ownerId,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'categoryId': categoryId,
        'price': price,
        // ignore: deprecated_member_use
        'accent': accent.value,
        'imageUrl': imageUrl,
        'isActive': isActive,
        'ownerId': ownerId,
      };

  factory Item.fromJson(Map<String, dynamic> json) {
    final dynamic rawAccent = json['accent'];
    final int accentValue = rawAccent is int
        ? rawAccent
        : int.tryParse((rawAccent ?? '0xFF5CD6FF').toString()) ?? 0xFF5CD6FF;
    return Item(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      categoryId: (json['categoryId'] ?? '').toString(),
      price: double.tryParse((json['price'] ?? '0').toString()) ?? 0,
      accent: Color(accentValue),
      imageUrl: (json['imageUrl'] ?? '').toString(),
      isActive: json['isActive'] != false,
      ownerId: (json['ownerId'] ?? '').toString(),
    );
  }
}
