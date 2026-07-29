import 'food_variant.dart';

class FoodMenuItem {
  const FoodMenuItem({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.category,
    required this.categoryId,
    required this.price,
    required this.variants,
    this.isTicket = false,
  });

  factory FoodMenuItem.fromJson(Map<String, dynamic> json) {
    final List<FoodVariant> parsedVariants =
        ((json['variant_list'] as List?) ?? const <Object?>[])
            .whereType<Object?>()
            .map((Object? variant) => Map<String, dynamic>.from(variant as Map))
            .map(FoodVariant.fromJson)
            .toList();
    final double basePrice =
        double.tryParse((json['price'] ?? '0').toString()) ?? 0;

    return FoodMenuItem(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString().trim(),
      imageUrl: (json['image'] ?? '').toString().trim(),
      category: (json['category'] ?? '').toString().trim(),
      categoryId: (json['category_id'] ?? '').toString().trim(),
      price: basePrice,
      isTicket: json['is_ticket'] == true,
      variants: parsedVariants.isEmpty
          ? <FoodVariant>[
              FoodVariant(
                id: '0',
                title: 'Default',
                price: basePrice,
              ),
            ]
          : parsedVariants,
    );
  }

  final String id;
  final String title;
  final String imageUrl;
  final String category;
  final String categoryId;
  final double price;
  final bool isTicket;
  final List<FoodVariant> variants;

  FoodVariant get defaultVariant => variants.first;
  bool get hasImage => imageUrl.isNotEmpty;
}
