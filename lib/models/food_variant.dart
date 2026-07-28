class FoodVariant {
  const FoodVariant({
    required this.id,
    required this.title,
    required this.price,
  });

  factory FoodVariant.fromJson(Map<String, dynamic> json) {
    return FoodVariant(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString().trim(),
      price: double.tryParse((json['price'] ?? '0').toString()) ?? 0,
    );
  }

  final String id;
  final String title;
  final double price;
}
