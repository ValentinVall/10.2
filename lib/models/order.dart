class Order {
  final int? id;
  final int userId;
  final double totalAmount;
  final String status;
  final DateTime createdAt;

  Order({
    this.id,
    required this.userId,
    required this.totalAmount,
    required this.status,
    required this.createdAt,
  });
}