import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

/// Central local database for TailorGo.
///
/// Customer, measurement and order records are stored locally for offline use.
/// Each record is scoped to the currently signed-in Firebase account, or to
/// the unassigned guest workspace when no account is signed in. IDs are UUIDs
/// to support cloud synchronisation.
class TailorGoDatabase {
  TailorGoDatabase._()
    : _databasePathOverride = null,
      _ownerUidProvider = _firebaseOwnerUid;

  /// Creates an isolated database instance for automated tests.
  ///
  /// The supplied path must point to a disposable test database. This
  /// constructor is not used by the application.
  TailorGoDatabase.forTesting(
    String databasePath, {
    String? Function()? ownerUidProvider,
  }) : _databasePathOverride = databasePath,
       _ownerUidProvider = ownerUidProvider ?? (() => null);

  static final TailorGoDatabase instance = TailorGoDatabase._();

  final String? _databasePathOverride;
  final String? Function() _ownerUidProvider;

  static String? _firebaseOwnerUid() {
    if (Firebase.apps.isEmpty) {
      return null;
    }
    return FirebaseAuth.instance.currentUser?.uid;
  }

  String? get _currentOwnerUid {
    final uid = _ownerUidProvider()?.trim();
    return uid == null || uid.isEmpty ? null : uid;
  }

  String _ownerWhere(String column, String? uid) =>
      uid == null ? '$column IS NULL' : '$column = ?';

  List<Object?> _ownerArgs(String? uid) =>
      uid == null ? <Object?>[] : <Object?>[uid];

  static const int databaseVersion = 2;
  static const String databaseName = 'tailorgo.db';

  static const Uuid _uuid = Uuid();

  static const List<String> orderStatuses = [
    'new',
    'in_progress',
    'ready',
    'delivered',
  ];

  Future<Database>? _databaseFuture;

  /// Opens the database once and reuses the same connection.
  Future<Database> get database {
    _databaseFuture ??= _openDatabase();
    return _databaseFuture!;
  }

  /// Opens the database and creates its tables when necessary.
  Future<Database> _openDatabase() async {
    final String databasePath;

    if (_databasePathOverride != null) {
      databasePath = _databasePathOverride;
    } else {
      final databaseDirectory = await getDatabasesPath();
      databasePath = p.join(databaseDirectory, databaseName);
    }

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
  Future<void> _createDatabase(Database db, int version) async {
    await db.execute('''
      CREATE TABLE customers (
        id TEXT PRIMARY KEY,
        owner_uid TEXT,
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
        owner_uid TEXT,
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
        owner_uid TEXT,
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

    await db.execute('''
      CREATE INDEX idx_customers_name
      ON customers(name)
    ''');

    await db.execute('''
      CREATE INDEX idx_customers_phone
      ON customers(phone)
    ''');

    await db.execute('''
      CREATE INDEX idx_measurements_customer
      ON measurement_sets(customer_id)
    ''');

    await db.execute('''
      CREATE INDEX idx_measurements_garment
      ON measurement_sets(customer_id, garment_type)
    ''');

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

    await db.execute('''
      CREATE INDEX idx_order_measurements_order
      ON order_measurements(order_id)
    ''');

    await db.execute('''
      CREATE INDEX idx_customers_owner_uid
      ON customers(owner_uid)
    ''');

    await db.execute('''
      CREATE INDEX idx_measurements_owner_uid
      ON measurement_sets(owner_uid)
    ''');

    await db.execute('''
      CREATE INDEX idx_orders_owner_uid
      ON orders(owner_uid)
    ''');
  }

  /// Upgrades existing databases without deleting customer or order data.
  ///
  /// Version 1 records remain unassigned (owner_uid = NULL). They are only
  /// assigned after the signed-in tailor explicitly confirms the claim.
  Future<void> _upgradeDatabase(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE customers ADD COLUMN owner_uid TEXT');

      await db.execute(
        'ALTER TABLE measurement_sets ADD COLUMN owner_uid TEXT',
      );

      await db.execute('ALTER TABLE orders ADD COLUMN owner_uid TEXT');

      await db.execute('''
        CREATE INDEX idx_customers_owner_uid
        ON customers(owner_uid)
      ''');

      await db.execute('''
        CREATE INDEX idx_measurements_owner_uid
        ON measurement_sets(owner_uid)
      ''');

      await db.execute('''
        CREATE INDEX idx_orders_owner_uid
        ON orders(owner_uid)
      ''');
    }
  }

  /// Generates a globally unique record ID.
  String newId() => _uuid.v4();

  /// Returns the current UTC timestamp in ISO 8601 format.
  String currentTimestamp() => DateTime.now().toUtc().toIso8601String();

  // ---------------------------------------------------------------------------
  // CUSTOMER MANAGEMENT
  // ---------------------------------------------------------------------------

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
    final normalizedPhone = phone == null || phone.trim().isEmpty
        ? null
        : phone.trim();

    if (normalizedName.isEmpty) {
      throw ArgumentError('Customer name cannot be empty.');
    }

    await db.insert('customers', {
      'id': id,
      'owner_uid': _currentOwnerUid,
      'name': normalizedName,
      'phone': normalizedPhone,
      'gender': gender,
      'created_at': timestamp,
      'updated_at': timestamp,
      'is_deleted': 0,
      'sync_status': 'pending',
    });

    return id;
  }

  /// Returns all active customers, newest first.
  ///
  /// If [searchQuery] is provided, searches customer names and phone numbers.
  Future<List<Map<String, dynamic>>> getCustomers({String? searchQuery}) async {
    final db = await database;
    final query = searchQuery?.trim() ?? '';
    final ownerUid = _currentOwnerUid;
    final ownerClause = _ownerWhere('owner_uid', ownerUid);
    final ownerArgs = _ownerArgs(ownerUid);

    if (query.isEmpty) {
      return db.query(
        'customers',
        where: 'is_deleted = ? AND $ownerClause',
        whereArgs: [0, ...ownerArgs],
        orderBy: 'created_at DESC',
      );
    }

    final searchPattern = '%$query%';

    return db.query(
      'customers',
      where:
          '''
        is_deleted = ?
        AND $ownerClause
        AND (
          name LIKE ? COLLATE NOCASE
          OR phone LIKE ? COLLATE NOCASE
        )
      ''',
      whereArgs: [0, ...ownerArgs, searchPattern, searchPattern],
      orderBy: 'created_at DESC',
    );
  }

  /// Returns one active customer using their existing ID.
  ///
  /// Returns null if the customer does not exist or has been deleted.
  Future<Map<String, dynamic>?> getCustomerById(String customerId) async {
    final db = await database;
    final ownerUid = _currentOwnerUid;

    final results = await db.query(
      'customers',
      where:
          'id = ? AND is_deleted = ? AND ${_ownerWhere('owner_uid', ownerUid)}',
      whereArgs: [customerId, 0, ..._ownerArgs(ownerUid)],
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
    final normalizedPhone = phone == null || phone.trim().isEmpty
        ? null
        : phone.trim();

    if (normalizedName.isEmpty) {
      throw ArgumentError('Customer name cannot be empty.');
    }

    final ownerUid = _currentOwnerUid;

    return db.update(
      'customers',
      {
        'name': normalizedName,
        'phone': normalizedPhone,
        'updated_at': currentTimestamp(),
        'sync_status': 'pending',
      },
      where:
          'id = ? AND is_deleted = ? AND ${_ownerWhere('owner_uid', ownerUid)}',
      whereArgs: [customerId, 0, ..._ownerArgs(ownerUid)],
    );
  }

  // ---------------------------------------------------------------------------
  // MEASUREMENT SET MANAGEMENT
  // ---------------------------------------------------------------------------

  /// Validates and converts a measurement map into JSON.
  String _encodeMeasurements(Map<String, dynamic> measurements) {
    if (measurements.isEmpty) {
      throw ArgumentError('At least one measurement value is required.');
    }

    try {
      return jsonEncode(measurements);
    } catch (_) {
      throw ArgumentError('The measurement values could not be saved.');
    }
  }

  /// Decodes a measurement JSON value.
  Map<String, dynamic> _decodeMeasurementsJson(String json) {
    final decoded = jsonDecode(json);

    if (decoded is! Map) {
      throw const FormatException(
        'Saved measurement data is not a valid measurement map.',
      );
    }

    return Map<String, dynamic>.from(decoded);
  }

  /// Converts a database row into a measurement-set record.
  Map<String, dynamic> _decodeMeasurementSet(Map<String, dynamic> row) {
    final result = Map<String, dynamic>.from(row);

    result['measurements'] = _decodeMeasurementsJson(
      result['measurements_json'] as String,
    );

    return result;
  }

  /// Creates a saved measurement set for an active customer.
  ///
  /// Returns the new measurement-set ID.
  Future<String> createMeasurementSet({
    required String customerId,
    required String garmentType,
    required String styleName,
    required Map<String, dynamic> measurements,
    String unit = 'cm',
    String? notes,
  }) async {
    final normalizedGarmentType = garmentType.trim();
    final normalizedStyleName = styleName.trim();
    final normalizedUnit = unit.trim().toLowerCase();
    final normalizedNotes = notes == null || notes.trim().isEmpty
        ? null
        : notes.trim();

    if (normalizedGarmentType.isEmpty) {
      throw ArgumentError('Garment type cannot be empty.');
    }

    if (normalizedStyleName.isEmpty) {
      throw ArgumentError('Style name cannot be empty.');
    }

    if (normalizedUnit != 'cm' && normalizedUnit != 'in') {
      throw ArgumentError('Measurement unit must be cm or in.');
    }

    final measurementsJson = _encodeMeasurements(measurements);

    final db = await database;
    final id = newId();
    final timestamp = currentTimestamp();

    final ownerUid = _currentOwnerUid;

    await db.transaction((txn) async {
      final customers = await txn.query(
        'customers',
        columns: ['id'],
        where:
            'id = ? AND is_deleted = ? AND ${_ownerWhere('owner_uid', ownerUid)}',
        whereArgs: [customerId, 0, ..._ownerArgs(ownerUid)],
        limit: 1,
      );

      if (customers.isEmpty) {
        throw StateError(
          'Cannot save measurements because the customer was not found.',
        );
      }

      await txn.insert('measurement_sets', {
        'id': id,
        'owner_uid': ownerUid,
        'customer_id': customerId,
        'garment_type': normalizedGarmentType,
        'style_name': normalizedStyleName,
        'unit': normalizedUnit,
        'measurements_json': measurementsJson,
        'notes': normalizedNotes,
        'created_at': timestamp,
        'updated_at': timestamp,
        'is_deleted': 0,
        'sync_status': 'pending',
      });
    });

    return id;
  }

  /// Returns all active measurement sets belonging to one customer.
  Future<List<Map<String, dynamic>>> getMeasurementSetsForCustomer(
    String customerId,
  ) async {
    final db = await database;
    final ownerUid = _currentOwnerUid;

    final rows = await db.query(
      'measurement_sets',
      where:
          '''
        customer_id = ?
        AND is_deleted = ?
        AND ${_ownerWhere('owner_uid', ownerUid)}
        AND EXISTS (
          SELECT 1 FROM customers c
          WHERE c.id = measurement_sets.customer_id
            AND c.owner_uid IS measurement_sets.owner_uid
        )
      ''',
      whereArgs: [customerId, 0, ..._ownerArgs(ownerUid)],
      orderBy: 'updated_at DESC, created_at DESC',
    );

    return rows.map(_decodeMeasurementSet).toList();
  }

  /// Returns one active measurement set by its ID.
  ///
  /// Returns null if the set does not exist or has been soft-deleted.
  Future<Map<String, dynamic>?> getMeasurementSetById(
    String measurementSetId,
  ) async {
    final db = await database;
    final ownerUid = _currentOwnerUid;

    final rows = await db.query(
      'measurement_sets',
      where:
          '''
        id = ?
        AND is_deleted = ?
        AND ${_ownerWhere('owner_uid', ownerUid)}
        AND EXISTS (
          SELECT 1 FROM customers c
          WHERE c.id = measurement_sets.customer_id
            AND c.owner_uid IS measurement_sets.owner_uid
        )
      ''',
      whereArgs: [measurementSetId, 0, ..._ownerArgs(ownerUid)],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return _decodeMeasurementSet(rows.first);
  }

  /// Updates an existing active measurement set.
  ///
  /// The ID, customer association and original creation date are preserved.
  Future<int> updateMeasurementSet({
    required String measurementSetId,
    required String garmentType,
    required String styleName,
    required Map<String, dynamic> measurements,
    String unit = 'cm',
    String? notes,
  }) async {
    final normalizedGarmentType = garmentType.trim();
    final normalizedStyleName = styleName.trim();
    final normalizedUnit = unit.trim().toLowerCase();
    final normalizedNotes = notes == null || notes.trim().isEmpty
        ? null
        : notes.trim();

    if (normalizedGarmentType.isEmpty) {
      throw ArgumentError('Garment type cannot be empty.');
    }

    if (normalizedStyleName.isEmpty) {
      throw ArgumentError('Style name cannot be empty.');
    }

    if (normalizedUnit != 'cm' && normalizedUnit != 'in') {
      throw ArgumentError('Measurement unit must be cm or in.');
    }

    final measurementsJson = _encodeMeasurements(measurements);

    final db = await database;
    final ownerUid = _currentOwnerUid;

    return db.update(
      'measurement_sets',
      {
        'garment_type': normalizedGarmentType,
        'style_name': normalizedStyleName,
        'unit': normalizedUnit,
        'measurements_json': measurementsJson,
        'notes': normalizedNotes,
        'updated_at': currentTimestamp(),
        'sync_status': 'pending',
      },
      where:
          'id = ? AND is_deleted = ? AND ${_ownerWhere('owner_uid', ownerUid)}',
      whereArgs: [measurementSetId, 0, ..._ownerArgs(ownerUid)],
    );
  }

  /// Soft-deletes a measurement set.
  ///
  /// The database record is retained, but it no longer appears in normal
  /// measurement-set queries.
  Future<int> softDeleteMeasurementSet(String measurementSetId) async {
    final db = await database;
    final ownerUid = _currentOwnerUid;

    return db.update(
      'measurement_sets',
      {
        'is_deleted': 1,
        'updated_at': currentTimestamp(),
        'sync_status': 'pending',
      },
      where:
          'id = ? AND is_deleted = ? AND ${_ownerWhere('owner_uid', ownerUid)}',
      whereArgs: [measurementSetId, 0, ..._ownerArgs(ownerUid)],
    );
  }

  // ---------------------------------------------------------------------------
  // ORDER MANAGEMENT
  // ---------------------------------------------------------------------------

  /// Converts a supplied date into a consistent ISO 8601 value.
  String _normalizeOrderDate(String value, {required String fieldName}) {
    final normalized = value.trim();
    final parsed = DateTime.tryParse(normalized);

    if (normalized.isEmpty || parsed == null) {
      throw ArgumentError('$fieldName must be a valid date.');
    }

    return parsed.toIso8601String();
  }

  /// Creates an order and its independent measurement snapshot.
  ///
  /// Supply either [measurementSetId] or [measurements], but not both.
  ///
  /// When [measurementSetId] is supplied, the saved measurement set must
  /// belong to the same customer and match the order's garment type.
  ///
  /// When [measurements] is supplied, those values are copied directly
  /// into the order snapshot.
  ///
  /// The snapshot is stored separately from the original measurement set.
  /// Future edits or soft-deletion of the original set will not change it.
  ///
  /// Returns the new order ID.
  Future<String> createOrder({
    required String customerId,
    required String garmentType,
    required String orderDate,
    String? styleName,
    String? dueDate,
    String? notes,
    String? measurementSetId,
    Map<String, dynamic>? measurements,
    String unit = 'cm',
  }) async {
    final normalizedGarmentType = garmentType.trim();
    final normalizedStyleName = styleName?.trim();
    final normalizedUnit = unit.trim().toLowerCase();
    final normalizedNotes = notes == null || notes.trim().isEmpty
        ? null
        : notes.trim();

    if (normalizedGarmentType.isEmpty) {
      throw ArgumentError('Order garment type cannot be empty.');
    }

    if ((measurementSetId == null) == (measurements == null)) {
      throw ArgumentError(
        'Provide either a saved measurement set or new measurements.',
      );
    }

    if (measurementSetId != null && measurementSetId.trim().isEmpty) {
      throw ArgumentError('Measurement-set ID cannot be empty.');
    }

    if (measurements != null &&
        (normalizedStyleName == null || normalizedStyleName.isEmpty)) {
      throw ArgumentError(
        'Style name cannot be empty when entering new measurements.',
      );
    }

    if (normalizedUnit != 'cm' && normalizedUnit != 'in') {
      throw ArgumentError('Measurement unit must be cm or in.');
    }

    final normalizedOrderDate = _normalizeOrderDate(
      orderDate,
      fieldName: 'Order date',
    );

    final normalizedDueDate = dueDate == null || dueDate.trim().isEmpty
        ? null
        : _normalizeOrderDate(dueDate, fieldName: 'Due date');

    final db = await database;
    final orderId = newId();
    final snapshotId = newId();
    final timestamp = currentTimestamp();

    final ownerUid = _currentOwnerUid;

    await db.transaction((txn) async {
      final customers = await txn.query(
        'customers',
        columns: ['id'],
        where:
            'id = ? AND is_deleted = ? AND ${_ownerWhere('owner_uid', ownerUid)}',
        whereArgs: [customerId, 0, ..._ownerArgs(ownerUid)],
        limit: 1,
      );

      if (customers.isEmpty) {
        throw StateError(
          'Cannot create the order because the customer was not found.',
        );
      }

      late final String snapshotGarmentType;
      late final String snapshotStyleName;
      late final String snapshotUnit;
      late final String snapshotMeasurementsJson;
      String? sourceMeasurementSetId;

      if (measurementSetId != null) {
        final sourceRows = await txn.query(
          'measurement_sets',
          where:
              '''
            id = ?
            AND customer_id = ?
            AND is_deleted = ?
            AND ${_ownerWhere('owner_uid', ownerUid)}
          ''',
          whereArgs: [measurementSetId, customerId, 0, ..._ownerArgs(ownerUid)],
          limit: 1,
        );

        if (sourceRows.isEmpty) {
          throw StateError(
            'The selected saved measurements could not be found '
            'for this customer.',
          );
        }

        final source = sourceRows.first;

        snapshotGarmentType = source['garment_type'] as String;

        if (snapshotGarmentType.toLowerCase() !=
            normalizedGarmentType.toLowerCase()) {
          throw ArgumentError(
            'The selected measurements do not match the order garment.',
          );
        }

        snapshotStyleName = source['style_name'] as String;
        snapshotUnit = source['unit'] as String;
        snapshotMeasurementsJson = source['measurements_json'] as String;

        // Confirm the saved JSON is a valid measurement map.
        _decodeMeasurementsJson(snapshotMeasurementsJson);

        sourceMeasurementSetId = measurementSetId;
      } else {
        snapshotGarmentType = normalizedGarmentType;
        snapshotStyleName = normalizedStyleName!;
        snapshotUnit = normalizedUnit;
        snapshotMeasurementsJson = _encodeMeasurements(measurements!);
      }

      await txn.insert('orders', {
        'id': orderId,
        'owner_uid': ownerUid,
        'customer_id': customerId,
        'garment_type': normalizedGarmentType,
        'style_name': snapshotStyleName,
        'status': 'new',
        'notes': normalizedNotes,
        'order_date': normalizedOrderDate,
        'due_date': normalizedDueDate,
        'created_at': timestamp,
        'updated_at': timestamp,
        'is_deleted': 0,
        'sync_status': 'pending',
      });

      await txn.insert('order_measurements', {
        'id': snapshotId,
        'order_id': orderId,
        'source_measurement_set_id': sourceMeasurementSetId,
        'garment_type': snapshotGarmentType,
        'style_name': snapshotStyleName,
        'unit': snapshotUnit,
        'measurements_json': snapshotMeasurementsJson,
        'created_at': timestamp,
      });
    });

    return orderId;
  }

  /// Decodes an order measurement snapshot.
  ///
  /// The decoded measurements are added under the `measurements` key.
  Map<String, dynamic> _decodeOrderMeasurement(Map<String, dynamic> row) {
    final result = Map<String, dynamic>.from(row);

    result['measurements'] = _decodeMeasurementsJson(
      result['measurements_json'] as String,
    );

    return result;
  }

  /// Returns all active orders.
  ///
  /// Optional filters:
  /// - [customerId] returns orders for one customer.
  /// - [status] returns orders with one status.
  ///
  /// Each result also includes the customer's name and phone number.
  Future<List<Map<String, dynamic>>> getOrders({
    String? customerId,
    String? status,
  }) async {
    if (status != null && !orderStatuses.contains(status)) {
      throw ArgumentError('Invalid order status.');
    }

    final db = await database;

    final conditions = <String>['o.is_deleted = 0'];

    final ownerUid = _currentOwnerUid;
    conditions.add(_ownerWhere('o.owner_uid', ownerUid));
    final arguments = <Object?>[..._ownerArgs(ownerUid)];

    if (customerId != null) {
      conditions.add('o.customer_id = ?');
      arguments.add(customerId);
    }

    if (status != null) {
      conditions.add('o.status = ?');
      arguments.add(status);
    }

    return db.rawQuery('''
      SELECT
        o.*,
        c.name AS customer_name,
        c.phone AS customer_phone
      FROM orders o
      INNER JOIN customers c
        ON c.id = o.customer_id
       AND c.owner_uid IS o.owner_uid
      WHERE ${conditions.join(' AND ')}
      ORDER BY o.order_date DESC, o.created_at DESC
      ''', arguments);
  }

  /// Returns one active order and its saved measurement snapshot.
  ///
  /// Returns null if the order does not exist or has been soft-deleted.
  Future<Map<String, dynamic>?> getOrderById(String orderId) async {
    final db = await database;
    final ownerUid = _currentOwnerUid;
    final ownerClause = _ownerWhere('o.owner_uid', ownerUid);

    final orderRows = await db.rawQuery(
      '''
      SELECT
        o.*,
        c.name AS customer_name,
        c.phone AS customer_phone
      FROM orders o
      INNER JOIN customers c
        ON c.id = o.customer_id
       AND c.owner_uid IS o.owner_uid
      WHERE o.id = ?
        AND o.is_deleted = 0
        AND $ownerClause
      LIMIT 1
      ''',
      [orderId, ..._ownerArgs(ownerUid)],
    );

    if (orderRows.isEmpty) {
      return null;
    }

    final order = Map<String, dynamic>.from(orderRows.first);

    final snapshotRows = await db.query(
      'order_measurements',
      where: 'order_id = ?',
      whereArgs: [orderId],
      limit: 1,
    );

    if (snapshotRows.isNotEmpty) {
      order['measurement_snapshot'] = _decodeOrderMeasurement(
        snapshotRows.first,
      );
    } else {
      order['measurement_snapshot'] = null;
    }

    return order;
  }

  /// Returns the measurement snapshot belonging to one active order.
  ///
  /// This reads the order's copied measurements, not the original
  /// measurement set.
  Future<Map<String, dynamic>?> getOrderMeasurementSnapshot(
    String orderId,
  ) async {
    final db = await database;
    final ownerUid = _currentOwnerUid;

    final orders = await db.query(
      'orders',
      columns: ['id'],
      where:
          '''
        id = ?
        AND is_deleted = ?
        AND ${_ownerWhere('owner_uid', ownerUid)}
        AND EXISTS (
          SELECT 1 FROM customers c
          WHERE c.id = orders.customer_id
            AND c.owner_uid IS orders.owner_uid
        )
      ''',
      whereArgs: [orderId, 0, ..._ownerArgs(ownerUid)],
      limit: 1,
    );

    if (orders.isEmpty) {
      return null;
    }

    final rows = await db.query(
      'order_measurements',
      where: 'order_id = ?',
      whereArgs: [orderId],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return _decodeOrderMeasurement(rows.first);
  }

  /// Updates the status of an active order.
  ///
  /// Valid statuses are:
  /// new, in_progress, ready and delivered.
  Future<int> updateOrderStatus({
    required String orderId,
    required String status,
  }) async {
    if (!orderStatuses.contains(status)) {
      throw ArgumentError('Invalid order status.');
    }

    final db = await database;
    final ownerUid = _currentOwnerUid;

    return db.update(
      'orders',
      {
        'status': status,
        'updated_at': currentTimestamp(),
        'sync_status': 'pending',
      },
      where:
          'id = ? AND is_deleted = ? AND ${_ownerWhere('owner_uid', ownerUid)}',
      whereArgs: [orderId, 0, ..._ownerArgs(ownerUid)],
    );
  }

  /// Updates an order's due date and notes.
  ///
  /// The original order date and measurement snapshot remain unchanged.
  Future<int> updateOrderDetails({
    required String orderId,
    String? dueDate,
    String? notes,
  }) async {
    final normalizedDueDate = dueDate == null || dueDate.trim().isEmpty
        ? null
        : _normalizeOrderDate(dueDate, fieldName: 'Due date');

    final normalizedNotes = notes == null || notes.trim().isEmpty
        ? null
        : notes.trim();

    final db = await database;
    final ownerUid = _currentOwnerUid;

    return db.update(
      'orders',
      {
        'due_date': normalizedDueDate,
        'notes': normalizedNotes,
        'updated_at': currentTimestamp(),
        'sync_status': 'pending',
      },
      where:
          'id = ? AND is_deleted = ? AND ${_ownerWhere('owner_uid', ownerUid)}',
      whereArgs: [orderId, 0, ..._ownerArgs(ownerUid)],
    );
  }

  /// Soft-deletes an order.
  ///
  /// Its record and measurement snapshot remain stored in the database.
  Future<int> softDeleteOrder(String orderId) async {
    final db = await database;
    final ownerUid = _currentOwnerUid;

    return db.update(
      'orders',
      {
        'is_deleted': 1,
        'updated_at': currentTimestamp(),
        'sync_status': 'pending',
      },
      where:
          'id = ? AND is_deleted = ? AND ${_ownerWhere('owner_uid', ownerUid)}',
      whereArgs: [orderId, 0, ..._ownerArgs(ownerUid)],
    );
  }

  /// Counts all records that have not yet been assigned to an account.
  ///
  /// Soft-deleted records are included so that historical data is not
  /// silently excluded from the ownership decision. Order measurement
  /// snapshots inherit ownership from their parent order.
  Future<Map<String, int>> getUnassignedRecordCounts() async {
    final db = await database;

    final customers =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM customers WHERE owner_uid IS NULL',
          ),
        ) ??
        0;

    final measurements =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM measurement_sets WHERE owner_uid IS NULL',
          ),
        ) ??
        0;

    final orders =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM orders WHERE owner_uid IS NULL',
          ),
        ) ??
        0;

    return {
      'customers': customers,
      'measurements': measurements,
      'orders': orders,
    };
  }

  /// Claims eligible unassigned records for a Firebase account.
  ///
  /// This method must only be called after the user explicitly confirms
  /// that the existing local records should belong to [ownerUid].
  ///
  /// Existing ownership is never overwritten. Measurement sets and orders
  /// are claimed only when their parent customer belongs to this account.
  /// The operation is atomic: if an ownership inconsistency is detected,
  /// the transaction is cancelled and no records are changed.
  Future<Map<String, int>> claimUnassignedRecordsForOwner(
    String ownerUid,
  ) async {
    final normalizedUid = ownerUid.trim();

    if (normalizedUid.isEmpty) {
      throw ArgumentError('Account UID cannot be empty.');
    }

    final db = await database;

    return db.transaction((txn) async {
      // Detect children that already have an owner different from their
      // parent customer. Do not make assumptions about inconsistent data.
      final measurementConflictRows = await txn.rawQuery('''
        SELECT COUNT(*) AS total
        FROM measurement_sets AS m
        INNER JOIN customers AS c ON c.id = m.customer_id
        WHERE m.owner_uid IS NOT NULL
          AND (
            c.owner_uid IS NULL
            OR m.owner_uid != c.owner_uid
          )
      ''');

      final orderConflictRows = await txn.rawQuery('''
        SELECT COUNT(*) AS total
        FROM orders AS o
        INNER JOIN customers AS c ON c.id = o.customer_id
        WHERE o.owner_uid IS NOT NULL
          AND (
            c.owner_uid IS NULL
            OR o.owner_uid != c.owner_uid
          )
      ''');

      final measurementConflicts =
          Sqflite.firstIntValue(measurementConflictRows) ?? 0;
      final orderConflicts = Sqflite.firstIntValue(orderConflictRows) ?? 0;

      if (measurementConflicts > 0 || orderConflicts > 0) {
        throw StateError(
          'Ownership conflicts were found. No records were transferred. '
          'Please resolve the ownership conflicts before continuing.',
        );
      }

      // Claim only unassigned customers. Records owned by another UID
      // remain unchanged.
      final claimedCustomers = await txn.update('customers', {
        'owner_uid': normalizedUid,
      }, where: 'owner_uid IS NULL');

      // Claim measurement sets only when their parent customer belongs
      // to the requested account.
      final claimedMeasurements = await txn.rawUpdate(
        '''
        UPDATE measurement_sets
        SET owner_uid = ?
        WHERE owner_uid IS NULL
          AND EXISTS (
            SELECT 1
            FROM customers AS c
            WHERE c.id = measurement_sets.customer_id
              AND c.owner_uid = ?
          )
        ''',
        [normalizedUid, normalizedUid],
      );

      // Claim orders only when their parent customer belongs to
      // the requested account.
      final claimedOrders = await txn.rawUpdate(
        '''
        UPDATE orders
        SET owner_uid = ?
        WHERE owner_uid IS NULL
          AND EXISTS (
            SELECT 1
            FROM customers AS c
            WHERE c.id = orders.customer_id
              AND c.owner_uid = ?
          )
        ''',
        [normalizedUid, normalizedUid],
      );

      return {
        'customers': claimedCustomers,
        'measurements': claimedMeasurements,
        'orders': claimedOrders,
      };
    });
  }

  // ---------------------------------------------------------------------------
  // DATABASE INITIALISATION
  // ---------------------------------------------------------------------------

  /// Allows the application to explicitly initialise the database.
  Future<void> initialize() async {
    await database;
  }

  /// Closes an isolated test database and allows the instance to be reopened.
  ///
  /// The application should keep using the shared [instance] and should not
  /// call this method during normal operation.
  Future<void> closeForTesting() async {
    final pendingDatabase = _databaseFuture;
    if (pendingDatabase == null) {
      return;
    }

    final db = await pendingDatabase;
    await db.close();
    _databaseFuture = null;
  }
}
