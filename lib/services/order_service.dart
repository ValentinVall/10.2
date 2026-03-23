import 'package:sqflite/sqflite.dart';
import '../db/orders_database.dart';
import '../models/order_item.dart';

class OrderService {
  final OrdersDatabase _db = OrdersDatabase.instance;

  Future<int?> createOrder(int userId, List<OrderItemRequest> items) async {
    final db = await _db.database;

    try {
      return await db.transaction((txn) async {
        double total = 0;

        for (var item in items) {
          final product = await txn.query(
            'products',
            where: 'id = ?',
            whereArgs: [item.productId],
          );

          if (product.isEmpty) throw Exception("Product not found");

          int stock = product.first['stock'] as int;
          double price = product.first['price'] as double;

          if (stock < item.quantity) {
            throw Exception("Not enough stock");
          }

          total += price * item.quantity;
        }

        final orderId = await txn.insert('orders', {
          'userId': userId,
          'totalAmount': total,
          'status': 'pending',
          'createdAt': DateTime.now().toIso8601String(),
        });

        Batch batch = txn.batch();

        for (var item in items) {
          final product = await txn.query(
            'products',
            where: 'id = ?',
            whereArgs: [item.productId],
          );

          double price = product.first['price'] as double;

          batch.insert('order_items', {
            'orderId': orderId,
            'productId': item.productId,
            'quantity': item.quantity,
            'price': price,
          });

          batch.rawUpdate(
            'UPDATE products SET stock = stock - ? WHERE id = ?',
            [item.quantity, item.productId],
          );
        }

        await batch.commit(noResult: true);

        return orderId;
      });
    } catch (e) {
      return null;
    }
  }

  Future<bool> cancelOrder(int orderId) async {
    final db = await _db.database;

    try {
      return await db.transaction((txn) async {
        final items = await txn.query(
          'order_items',
          where: 'orderId = ?',
          whereArgs: [orderId],
        );

        for (var item in items) {
          await txn.rawUpdate(
            'UPDATE products SET stock = stock + ? WHERE id = ?',
            [item['quantity'], item['productId']],
          );
        }

        await txn.update(
          'orders',
          {'status': 'cancelled'},
          where: 'id = ?',
          whereArgs: [orderId],
        );

        return true;
      });
    } catch (e) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getOrders() async {
    final db = await _db.database;
    return db.query('orders', orderBy: 'createdAt DESC');
  }

  Future<List<Map<String, dynamic>>> getProducts() async {
    final db = await _db.database;
    return db.query('products');
  }

  Future<void> updateProductStock(int productId, int newStock) async {
    final db = await _db.database;

    await db.update(
      'products',
      {'stock': newStock},
      where: 'id = ?',
      whereArgs: [productId],
    );
  }

  Future<void> updateOrdersStatus(List<int> ids, String status) async {
    final db = await _db.database;
    final batch = db.batch();

    for (var id in ids) {
      batch.update(
        'orders',
        {'status': status},
        where: 'id = ?',
        whereArgs: [id],
      );
    }

    await batch.commit(noResult: true);
  }

  Future<void> deleteOldOrders(DateTime before) async {
    final db = await _db.database;

    await db.delete(
      'orders',
      where: 'createdAt < ? AND status = ?',
      whereArgs: [before.toIso8601String(), 'completed'],
    );
  }

  Future<Map<String, dynamic>?> getOrderDetails(int id) async {
    final db = await _db.database;

    final order = await db.rawQuery('''
SELECT o.*, COUNT(oi.id) as itemsCount
FROM orders o
LEFT JOIN order_items oi ON o.id = oi.orderId
WHERE o.id = ?
GROUP BY o.id
''', [id]);

    if (order.isEmpty) return null;

    final items = await db.rawQuery('''
SELECT oi.*, p.name as productName
FROM order_items oi
JOIN products p ON oi.productId = p.id
WHERE oi.orderId = ?
''', [id]);

    return {
      'order': order.first,
      'items': items,
    };
  }

  Future<List<Map<String, dynamic>>> getTopProducts(int limit) async {
    final db = await _db.database;

    return db.rawQuery('''
SELECT p.name, SUM(oi.quantity) as totalSold
FROM products p
JOIN order_items oi ON p.id = oi.productId
JOIN orders o ON o.id = oi.orderId
WHERE o.status = 'completed'
GROUP BY p.id
ORDER BY totalSold DESC
LIMIT ?
''', [limit]);
  }

  Future<void> addProduct(
    String name,
    double price,
    int stock,
  ) async {
    final db = await _db.database;

    await db.insert('products', {
      'name': name,
      'price': price,
      'stock': stock,
      'createdAt': DateTime.now().toIso8601String(),
    });
  }

  Future<Map<String, dynamic>> getStats() async {
    final db = await _db.database;

    final revenue = await db.rawQuery('''
SELECT SUM(totalAmount) as revenue
FROM orders WHERE status = 'completed'
''');

    final counts = await db.rawQuery('''
SELECT 
COUNT(*) as total,
SUM(CASE WHEN status='pending' THEN 1 ELSE 0 END) as pending,
SUM(CASE WHEN status='completed' THEN 1 ELSE 0 END) as completed,
SUM(CASE WHEN status='cancelled' THEN 1 ELSE 0 END) as cancelled
FROM orders
''');

    return {
      'revenue': revenue.first['revenue'] ?? 0,
      'counts': counts.first,
    };
  }
}