import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  factory DatabaseHelper() {
    return _instance;
  }

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'almarri_shipping.db');
    return await openDatabase(
      path,
      version: 3,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Add local_users table if upgrading from V1
      await db.execute('''
        CREATE TABLE local_users(
          username TEXT PRIMARY KEY,
          password TEXT, 
          user_data TEXT, 
          last_login TEXT
        )
      ''');
    }

    if (oldVersion < 3) {
      // Version 3: Insert Default Admin User
      await db.insert('local_users', {
        'username': 'admin',
        'password': 'admin', // Default Password
        'user_data':
            '{"status":"success", "username":"admin", "is_superuser":true, "message":"Default Offline Admin"}',
        'last_login': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    // 1. Orders Table
    await db.execute('''
      CREATE TABLE orders(
        local_id INTEGER PRIMARY KEY AUTOINCREMENT,
        id INTEGER UNIQUE,
        order_number TEXT,
        sender_name TEXT,
        sender_phone TEXT,
        status TEXT,
        total_amount REAL,
        paid_amount REAL,
        is_synced INTEGER DEFAULT 0,
        last_updated TEXT
      )
    ''');

    // 2. Sync Queue Table
    await db.execute('''
      CREATE TABLE sync_queue(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        action_type TEXT,
        payload TEXT,
        timestamp TEXT,
        retry_count INTEGER DEFAULT 0
      )
    ''');

    // 3. Local Users Table (For Multi-User Offline Login)
    await db.execute('''
      CREATE TABLE local_users(
        username TEXT PRIMARY KEY,
        password TEXT, 
        user_data TEXT, 
        last_login TEXT
      )
    ''');

    // Insert Default Admin
    await db.insert('local_users', {
      'username': 'admin',
      'password': 'admin',
      'user_data':
          '{"status":"success", "username":"admin", "is_superuser":true, "message":"Default Offline Admin"}',
      'last_login': DateTime.now().toIso8601String(),
    });
  }

  // --- Orders Helpers ---

  Future<int> insertOrder(
    Map<String, dynamic> order, {
    bool isSynced = false,
  }) async {
    final db = await database;
    // If it comes from server, it has an 'id'.
    // If local, 'id' might be null.
    order['is_synced'] = isSynced ? 1 : 0;

    // Avoid conflict if ID exists
    if (order['id'] != null) {
      return await db.insert(
        'orders',
        order,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      return await db.insert('orders', order);
    }
  }

  Future<void> insertOrdersBulk(
    List<Map<String, dynamic>> orders, {
    bool isSynced = false,
  }) async {
    final db = await database;
    final batch = db.batch();
    for (var order in orders) {
      order['is_synced'] = isSynced ? 1 : 0;
      if (order['id'] != null) {
        batch.insert(
          'orders',
          order,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      } else {
        batch.insert('orders', order);
      }
    }
    await batch.commit(noResult: true);
  }

  Future<List<Map<String, dynamic>>> getOrders() async {
    final db = await database;
    return await db.query('orders', orderBy: 'local_id DESC');
  }

  Future<void> clearOrders() async {
    final db = await database;
    await db.delete('orders');
  }

  // --- Queue Helpers ---

  Future<int> queueAction(String actionType, String payload) async {
    final db = await database;
    return await db.insert('sync_queue', {
      'action_type': actionType,
      'payload': payload,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getPendingActions() async {
    final db = await database;
    return await db.query('sync_queue', orderBy: 'timestamp ASC');
  }

  Future<void> removeAction(int id) async {
    final db = await database;
    await db.delete('sync_queue', where: 'id = ?', whereArgs: [id]);
  }

  // --- User Helpers ---

  Future<void> saveUser(
    String username,
    String password,
    String userData,
  ) async {
    final db = await database;
    await db.insert('local_users', {
      'username': username,
      'password': password,
      'user_data': userData,
      'last_login': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, dynamic>?> getUser(
    String username,
    String password,
  ) async {
    final db = await database;
    final results = await db.query(
      'local_users',
      where: 'username = ? AND password = ?',
      whereArgs: [username, password],
    );
    if (results.isNotEmpty) {
      return results.first;
    }
    return null;
  }
}
