
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

/// Central local database for TailorGo.
///
/// All customer, measurement and order data is stored on this device.
/// IDs are UUIDs to support future cloud synchronisation.
class TailorGoDatabase {
  TailorGoDatabase._();

  static final TailorGoDatabase instance = TailorGoDatabase._();

  static const int databaseVersion = 1;
  static const String databaseName = 'tailorgo.db';

  static const Uuid _uuid = Uuid();

  Future<Database>? _databaseFuture;

  /// Opens the database once and reuses the same connection.
  Future<Database> get database {
    _databaseFuture ??= _openDatabase();
    return _databaseFuture!;
  }

  /// Opens the database and creates its tables when necessary.
  Future<Database> _openDatabase() async {
    final databaseDirectory = await getDatabasesPath();
    final databasePath = p.join(databaseDirectory, databaseName);

    return openDatabase(
      databasePath,
      version: databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDatabase,
      onUpgrade: _upgradeDatabase,
    );
  }

  /// Creates all initial database tables.
  Future<void> _createDatabase(
    Database db,
    int version,
  ) async {
    await db.execute('''
      CREATE TABLE customers (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL COLLATE NOCASE,
        phone TEXT,
        gender TEXT,
        photo_path TEXT,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        last_synced_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE measurement_sets (
        id TEXT PRIMARY KEY,
        customer_id TEXT NOT NULL,
        garment_type TEXT NOT NULL,
        style_name TEXT NOT NULL,
        unit TEXT NOT NULL DEFAULT 'cm'
          CHECK (unit IN ('cm', 'in')),
        measurements_json TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        last_synced_at TEXT,
        FOREIGN KEY (customer_id)
          REFERENCES customers(id)
          ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE orders (
        id TEXT PRIMARY KEY,
        customer_id TEXT NOT NULL,
        order_number TEXT,
        garment_type TEXT NOT NULL,
        style_name TEXT,
        fabric_photo_path TEXT,
        finished_photo_path TEXT,
        status TEXT NOT NULL DEFAULT 'new'
          CHECK (
            status IN (
              'new',
              'in_progress',
              'ready',
              'delivered'
            )
          ),
        notes TEXT,
        order_date TEXT NOT NULL,
        due_date TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        last_synced_at TEXT,
        FOREIGN KEY (customer_id)
          REFERENCES customers(id)
          ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE order_measurements (
        id TEXT PRIMARY KEY,
        order_id TEXT NOT NULL,
        source_measurement_set_id TEXT,
        garment_type TEXT NOT NULL,
        style_name TEXT,
        unit TEXT NOT NULL DEFAULT 'cm'
          CHECK (unit IN ('cm', 'in')),
        measurements_json TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (order_id)
          REFERENCES orders(id)
          ON DELETE CASCADE,
        FOREIGN KEY (source_measurement_set_id)
          REFERENCES measurement_sets(id)
          ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE app_settings (
        setting_key TEXT PRIMARY KEY,
        setting_value TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // Customer searches.
    await db.execute('''
      CREATE INDEX idx_customers_name
      ON customers(name)
    ''');

    await db.execute('''
      CREATE INDEX idx_customers_phone
      ON customers(phone)
    ''');

    // Measurement history and filtering.
    await db.execute('''
      CREATE INDEX idx_measurements_customer
      ON measurement_sets(customer_id)
    ''');

    await db.execute('''
      CREATE INDEX idx_measurements_garment
      ON measurement_sets(customer_id, garment_type)
    ''');

    // Order history and status filtering.
    await db.execute('''
      CREATE INDEX idx_orders_customer
      ON orders(customer_id)
    ''');

    await db.execute('''
      CREATE INDEX idx_orders_status
      ON orders(status)
    ''');

    await db.execute('''
      CREATE INDEX idx_orders_date
      ON orders(order_date)
    ''');

    // Finding an order's measurement snapshot.
    await db.execute('''
      CREATE INDEX idx_order_measurements_order
      ON order_measurements(order_id)
    ''');
  }

  /// Future database schema changes will be added here.
  ///
  /// Never delete existing customer or order data during upgrades.
  Future<void> _upgradeDatabase(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    // Future migrations will be added here.
  }

  /// Generates a globally unique record ID.
  String newId() => _uuid.v4();

  /// Returns the current UTC timestamp in ISO 8601 format.
  String currentTimestamp() =>
      DateTime.now().toUtc().toIso8601String();

  /// Creates a customer profile and returns its unique ID.
  ///
  /// A new profile is created each time; customers are not automatically
  /// merged based on name or phone number.
  Future<String> createCustomer({
    required String name,
    required String gender,
    String? phone,
  }) async {
    final db = await database;
    final id = newId();
    final timestamp = currentTimestamp();

    final normalizedName = name.trim();
    final normalizedPhone =
        phone == null || phone.trim().isEmpty ? null : phone.trim();

    if (normalizedName.isEmpty) {
      throw ArgumentError('Customer name cannot be empty.');
    }

    await db.insert(
      'customers',
      {
        'id': id,
        'name': normalizedName,
        'phone': normalizedPhone,
        'gender': gender,
        'created_at': timestamp,
        'updated_at': timestamp,
        'is_deleted': 0,
        'sync_status': 'pending',
      },
    );

    return id;
  }

  /// Returns all active customers, newest first.
  ///
  /// If [searchQuery] is provided, searches customer names and phone numbers.
  Future<List<Map<String, dynamic>>> getCustomers({
    String? searchQuery,
  }) async {
    final db = await database;
    final query = searchQuery?.trim() ?? '';

    if (query.isEmpty) {
      return db.query(
        'customers',
        where: 'is_deleted = ?',
        whereArgs: [0],
        orderBy: 'created_at DESC',
      );
    }

    final searchPattern = '%$query%';

    return db.query(
      'customers',
      where: '''
        is_deleted = ?
        AND (
          name LIKE ? COLLATE NOCASE
          OR phone LIKE ? COLLATE NOCASE
        )
      ''',
      whereArgs: [
        0,
        searchPattern,
        searchPattern,
      ],
      orderBy: 'created_at DESC',
    );
  }

  /// Returns one active customer using their existing ID.
  ///
  /// Returns null if the customer does not exist or has been deleted.
  Future<Map<String, dynamic>?> getCustomerById(
    String customerId,
  ) async {
    final db = await database;

    final results = await db.query(
      'customers',
      where: 'id = ? AND is_deleted = ?',
      whereArgs: [
        customerId,
        0,
      ],
      limit: 1,
    );

    if (results.isEmpty) {
      return null;
    }

    return results.first;
  }

  /// Updates a customer's name and phone number.
  ///
  /// The customer's ID and other profile information remain unchanged.
  /// Returns the number of rows updated.
  Future<int> updateCustomer({
    required String customerId,
    required String name,
    String? phone,
  }) async {
    final db = await database;

    final normalizedName = name.trim();
    final normalizedPhone =
        phone == null || phone.trim().isEmpty ? null : phone.trim();

    if (normalizedName.isEmpty) {
      throw ArgumentError('Customer name cannot be empty.');
    }

    return db.update(
      'customers',
      {
        'name': normalizedName,
        'phone': normalizedPhone,
        'updated_at': currentTimestamp(),
        'sync_status': 'pending',
      },
      where: 'id = ? AND is_deleted = ?',
      whereArgs: [
        customerId,
        0,
      ],
    );
  }

  /// Allows the application to explicitly initialise the database.
  Future<void> initialize() async {
    await database;
  }
}
