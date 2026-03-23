import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class OrdersDatabase {
  static final OrdersDatabase instance = OrdersDatabase._init();
  static Database? _database;

  OrdersDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('orders.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final path = join(await getDatabasesPath(), filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
CREATE TABLE products (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  price REAL NOT NULL,
  stock INTEGER NOT NULL
)
''');

    await db.execute('''
CREATE TABLE orders (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  userId INTEGER NOT NULL,
  totalAmount REAL NOT NULL,
  status TEXT NOT NULL,
  createdAt TEXT NOT NULL
)
''');

    await db.execute('''
CREATE TABLE order_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  orderId INTEGER NOT NULL,
  productId INTEGER NOT NULL,
  quantity INTEGER NOT NULL,
  price REAL NOT NULL,
  FOREIGN KEY (orderId) REFERENCES orders(id) ON DELETE CASCADE,
  FOREIGN KEY (productId) REFERENCES products(id)
)
''');

    await db.execute('CREATE INDEX idx_order_user ON orders(userId)');
    await db.execute('CREATE INDEX idx_item_order ON order_items(orderId)');
    await db.execute('CREATE INDEX idx_item_product ON order_items(productId)');

    await db.insert('products', {'name': 'Phone', 'price': 500, 'stock': 10});
    await db.insert('products', {'name': 'Laptop', 'price': 1200, 'stock': 5});
    await db.insert('products', {'name': 'Headphones', 'price': 100, 'stock': 20});
  }
}