/// A single line within an order (item + quantity).
class OrderLine {
  const OrderLine({
    required this.itemId,
    required this.itemName,
    required this.categoryId,
    required this.unitPrice,
    required this.quantity,
  });

  final String itemId;
  final String itemName;
  final String categoryId;
  final double unitPrice;
  final int quantity;

  double get lineTotal => unitPrice * quantity;
}
