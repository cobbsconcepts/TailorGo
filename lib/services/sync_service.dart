import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:sqflite/sqflite.dart';

import '../data/local/tailorgo_database.dart';

/// Result of one completed synchronization.
class SyncResult {
  const SyncResult({
    required this.customersUploaded,
    required this.measurementsUploaded,
    required this.ordersUploaded,
    required this.customersDownloaded,
    required this.measurementsDownloaded,
    required this.ordersDownloaded,
  });

  final int customersUploaded;
  final int measurementsUploaded;
  final int ordersUploaded;

  final int customersDownloaded;
  final int measurementsDownloaded;
  final int ordersDownloaded;

  int get totalUploaded =>
      customersUploaded + measurementsUploaded + ordersUploaded;

  int get totalDownloaded =>
      customersDownloaded + measurementsDownloaded + ordersDownloaded;
}

/// Synchronizes the local SQLite database with the signed-in user's
/// Firestore workspace.
///
/// Firestore paths:
/// users/{uid}/customers/{customerId}
/// users/{uid}/measurementSets/{measurementSetId}
/// users/{uid}/orders/{orderId}
///
/// This service deliberately does not synchronize local image paths.
/// Cloud photo storage will be implemented separately.
class SyncService {
  SyncService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    TailorGoDatabase? database,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _database = database ?? TailorGoDatabase.instance;

  static final SyncService instance = SyncService();

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final TailorGoDatabase _database;

  bool _isSyncing = false;

  static const int _batchLimit = 450;

  /// Synchronizes the currently signed-in user's records.
  ///
  /// Guest records are never uploaded. A signed-in user can only synchronize
  /// rows whose owner_uid matches their Firebase UID.
  Future<SyncResult> syncNow() async {
    if (_isSyncing) {
      throw StateError('A synchronization is already in progress.');
    }

    if (Firebase.apps.isEmpty) {
      throw StateError('Firebase has not been initialized.');
    }

    final user = _auth.currentUser;

    if (user == null || user.uid.trim().isEmpty) {
      throw StateError('Please sign in before synchronizing TailorGo.');
    }

    final uid = user.uid;
    _isSyncing = true;

    try {
      final db = await _database.database;

      _ensureCurrentUser(uid);

      // Download parent records before their dependent records.
      final customerSnapshot = await _firestore
          .collection('users')
          .doc(uid)
          .collection('customers')
          .get();

      _ensureCurrentUser(uid);

      var customersDownloaded = 0;

      for (final document in customerSnapshot.docs) {
        _ensureCurrentUser(uid);

        final imported = await _mergeCustomer(
          db,
          uid,
          document.id,
          document.data(),
        );

        if (imported) {
          customersDownloaded++;
        }
      }

      final measurementSnapshot = await _firestore
          .collection('users')
          .doc(uid)
          .collection('measurementSets')
          .get();

      _ensureCurrentUser(uid);

      var measurementsDownloaded = 0;

      for (final document in measurementSnapshot.docs) {
        _ensureCurrentUser(uid);

        final imported = await _mergeMeasurement(
          db,
          uid,
          document.id,
          document.data(),
        );

        if (imported) {
          measurementsDownloaded++;
        }
      }

      final orderSnapshot = await _firestore
          .collection('users')
          .doc(uid)
          .collection('orders')
          .get();

      _ensureCurrentUser(uid);

      var ordersDownloaded = 0;

      for (final document in orderSnapshot.docs) {
        _ensureCurrentUser(uid);

        final imported = await _mergeOrder(
          db,
          uid,
          document.id,
          document.data(),
        );

        if (imported) {
          ordersDownloaded++;
        }
      }

      // Upload pending records after cloud records have been merged.
      _ensureCurrentUser(uid);

      final customersUploaded = await _pushCustomers(db, uid);

      _ensureCurrentUser(uid);

      final measurementsUploaded = await _pushMeasurements(db, uid);

      _ensureCurrentUser(uid);

      final ordersUploaded = await _pushOrders(db, uid);

      _ensureCurrentUser(uid);

      return SyncResult(
        customersUploaded: customersUploaded,
        measurementsUploaded: measurementsUploaded,
        ordersUploaded: ordersUploaded,
        customersDownloaded: customersDownloaded,
        measurementsDownloaded: measurementsDownloaded,
        ordersDownloaded: ordersDownloaded,
      );
    } finally {
      _isSyncing = false;
    }
  }

  // ---------------------------------------------------------------------------
  // AUTHENTICATION SAFETY
  // ---------------------------------------------------------------------------

  void _ensureCurrentUser(String expectedUid) {
    final currentUid = _auth.currentUser?.uid;

    if (currentUid == null || currentUid != expectedUid) {
      throw StateError(
        'The signed-in account changed during synchronization. '
        'Please try again.',
      );
    }
  }

  // ---------------------------------------------------------------------------
  // VALUE CONVERSION
  // ---------------------------------------------------------------------------

  String _stringValue(dynamic value, {String fallback = ''}) {
    if (value == null) {
      return fallback;
    }

    return value.toString();
  }

  String? _nullableString(dynamic value) {
    if (value == null) {
      return null;
    }

    final result = value.toString().trim();
    return result.isEmpty ? null : result;
  }

  int _deletedValue(dynamic value) {
    if (value == true) {
      return 1;
    }

    if (value == false || value == null) {
      return 0;
    }

    if (value is num) {
      return value == 0 ? 0 : 1;
    }

    return 0;
  }

  DateTime _dateValue(dynamic value) {
    if (value is Timestamp) {
      return value.toDate().toUtc();
    }

    if (value is DateTime) {
      return value.toUtc();
    }

    if (value is String) {
      return DateTime.tryParse(value)?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    }

    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  String _dateString(dynamic value) {
    return _dateValue(value).toIso8601String();
  }

  Map<String, dynamic> _measurementMap(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    if (value is String) {
      try {
        final decoded = jsonDecode(value);

        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        // Invalid measurement data is rejected below.
      }
    }

    throw const FormatException(
      'Cloud measurement data is not a valid measurement map.',
    );
  }

  String _measurementJson(dynamic value) {
    return jsonEncode(_measurementMap(value));
  }

  /// Protects pending local changes against cloud overwrites.
  ///
  /// A pending local change always wins until it has successfully uploaded.
  /// This is essential for soft deletions: an older cloud record must not
  /// restore a locally deleted measurement before its tombstone is uploaded.
  bool _localIsNewer(Map<String, dynamic> local, Map<String, dynamic> cloud) {
    if (local['sync_status'] == 'pending') {
      return true;
    }

    final localDate = _dateValue(local['updated_at']);
    final cloudDate = _dateValue(cloud['updated_at']);

    return localDate.isAfter(cloudDate);
  }

  // ---------------------------------------------------------------------------
  // LOCAL OWNERSHIP CHECKS
  // ---------------------------------------------------------------------------

  /// Rejects a cloud record if its ID already belongs to another local
  /// account or to unassigned guest data.
  ///
  /// This prevents an insert from colliding with a different owner's row.
  Future<void> _ensureNoForeignOwnerCollision(
    DatabaseExecutor executor,
    String table,
    String id,
    String uid,
  ) async {
    final rows = await executor.query(
      table,
      columns: ['id', 'owner_uid'],
      where: 'id = ? AND (owner_uid IS NULL OR owner_uid != ?)',
      whereArgs: [id, uid],
      limit: 1,
    );

    if (rows.isNotEmpty) {
      throw StateError(
        'Ownership conflict detected while importing $table record $id. '
        'The local record belongs to another account or is unassigned. '
        'No ownership changes were made.',
      );
    }
  }

  Future<Map<String, dynamic>?> _findLocalRecord(
    DatabaseExecutor executor,
    String table,
    String id,
    String uid,
  ) async {
    final rows = await executor.query(
      table,
      where: 'id = ? AND owner_uid = ?',
      whereArgs: [id, uid],
      limit: 1,
    );

    return rows.isEmpty ? null : rows.first;
  }

  Future<bool> _customerBelongsToUser(
    DatabaseExecutor executor,
    String customerId,
    String uid,
  ) async {
    final rows = await executor.query(
      'customers',
      columns: ['id'],
      where: 'id = ? AND owner_uid = ?',
      whereArgs: [customerId, uid],
      limit: 1,
    );

    return rows.isNotEmpty;
  }

  // ---------------------------------------------------------------------------
  // CUSTOMER DOWNLOAD / MERGE
  // ---------------------------------------------------------------------------

  Future<bool> _mergeCustomer(
    Database db,
    String uid,
    String id,
    Map<String, dynamic> cloud,
  ) async {
    final name = _stringValue(cloud['name']).trim();

    if (name.isEmpty) {
      throw FormatException('Cloud customer $id has no name.');
    }

    final cloudUpdatedAt = _dateString(cloud['updated_at']);
    final cloudCreatedAt = _dateString(cloud['created_at']);

    return db.transaction((txn) async {
      await _ensureNoForeignOwnerCollision(txn, 'customers', id, uid);

      final local = await _findLocalRecord(txn, 'customers', id, uid);

      if (local != null && _localIsNewer(local, cloud)) {
        if (local['sync_status'] != 'pending') {
          await txn.update(
            'customers',
            {'sync_status': 'pending'},
            where: 'id = ? AND owner_uid = ?',
            whereArgs: [id, uid],
          );
        }

        return false;
      }

      final values = <String, Object?>{
        'owner_uid': uid,
        'name': name,
        'phone': _nullableString(cloud['phone']),
        'gender': _nullableString(cloud['gender']),
        // Preserve a device-specific local image path.
        'photo_path': local?['photo_path'],
        'notes': _nullableString(cloud['notes']),
        'created_at': cloudCreatedAt,
        'updated_at': cloudUpdatedAt,
        'is_deleted': _deletedValue(cloud['is_deleted']),
        'sync_status': 'synced',
        'last_synced_at': _database.currentTimestamp(),
      };

      if (local == null) {
        await txn.insert('customers', {'id': id, ...values});
      } else {
        await txn.update(
          'customers',
          values,
          where: 'id = ? AND owner_uid = ?',
          whereArgs: [id, uid],
        );
      }

      return true;
    });
  }

  // ---------------------------------------------------------------------------
  // MEASUREMENT DOWNLOAD / MERGE
  // ---------------------------------------------------------------------------

  Future<bool> _mergeMeasurement(
    Database db,
    String uid,
    String id,
    Map<String, dynamic> cloud,
  ) async {
    final customerId = _stringValue(cloud['customer_id']).trim();

    if (customerId.isEmpty) {
      throw FormatException('Cloud measurement set $id has no customer ID.');
    }

    final measurementsJson = _measurementJson(
      cloud['measurements'] ?? cloud['measurements_json'],
    );

    final garmentType = _stringValue(cloud['garment_type']).trim();
    final styleName = _stringValue(cloud['style_name']).trim();
    final unit = _stringValue(cloud['unit'], fallback: 'cm');

    if (garmentType.isEmpty || styleName.isEmpty) {
      throw FormatException(
        'Cloud measurement set $id has incomplete garment details.',
      );
    }

    if (unit != 'cm' && unit != 'in') {
      throw FormatException('Cloud measurement set $id has an invalid unit.');
    }

    return db.transaction((txn) async {
      if (!await _customerBelongsToUser(txn, customerId, uid)) {
        // Do not import a child record without its account-owned customer.
        return false;
      }

      await _ensureNoForeignOwnerCollision(txn, 'measurement_sets', id, uid);

      final local = await _findLocalRecord(txn, 'measurement_sets', id, uid);

      if (local != null && _localIsNewer(local, cloud)) {
        if (local['sync_status'] != 'pending') {
          await txn.update(
            'measurement_sets',
            {'sync_status': 'pending'},
            where: 'id = ? AND owner_uid = ?',
            whereArgs: [id, uid],
          );
        }

        return false;
      }

      final values = <String, Object?>{
        'owner_uid': uid,
        'customer_id': customerId,
        'garment_type': garmentType,
        'style_name': styleName,
        'unit': unit,
        'measurements_json': measurementsJson,
        'notes': _nullableString(cloud['notes']),
        'created_at': _dateString(cloud['created_at']),
        'updated_at': _dateString(cloud['updated_at']),
        'is_deleted': _deletedValue(cloud['is_deleted']),
        'sync_status': 'synced',
        'last_synced_at': _database.currentTimestamp(),
      };

      if (local == null) {
        await txn.insert('measurement_sets', {'id': id, ...values});
      } else {
        await txn.update(
          'measurement_sets',
          values,
          where: 'id = ? AND owner_uid = ?',
          whereArgs: [id, uid],
        );
      }

      return true;
    });
  }

  // ---------------------------------------------------------------------------
  // ORDER DOWNLOAD / MERGE
  // ---------------------------------------------------------------------------

  Future<bool> _mergeOrder(
    Database db,
    String uid,
    String id,
    Map<String, dynamic> cloud,
  ) async {
    final customerId = _stringValue(cloud['customer_id']).trim();

    if (customerId.isEmpty) {
      throw FormatException('Cloud order $id has no customer ID.');
    }

    final garmentType = _stringValue(cloud['garment_type']).trim();

    if (garmentType.isEmpty) {
      throw FormatException('Cloud order $id has no garment type.');
    }

    final status = _stringValue(cloud['status'], fallback: 'new');

    if (!TailorGoDatabase.orderStatuses.contains(status)) {
      throw FormatException('Cloud order $id has an invalid status.');
    }

    final snapshotValue = cloud['measurement_snapshot'];

    return db.transaction((txn) async {
      if (!await _customerBelongsToUser(txn, customerId, uid)) {
        return false;
      }

      await _ensureNoForeignOwnerCollision(txn, 'orders', id, uid);

      final local = await _findLocalRecord(txn, 'orders', id, uid);

      if (local != null && _localIsNewer(local, cloud)) {
        if (local['sync_status'] != 'pending') {
          await txn.update(
            'orders',
            {'sync_status': 'pending'},
            where: 'id = ? AND owner_uid = ?',
            whereArgs: [id, uid],
          );
        }

        return false;
      }

      final values = <String, Object?>{
        'owner_uid': uid,
        'customer_id': customerId,
        'order_number': _nullableString(cloud['order_number']),
        'garment_type': garmentType,
        'style_name': _nullableString(cloud['style_name']),
        // Preserve device-specific image paths.
        'fabric_photo_path': local?['fabric_photo_path'],
        'finished_photo_path': local?['finished_photo_path'],
        'status': status,
        'notes': _nullableString(cloud['notes']),
        'order_date': _dateString(cloud['order_date']),
        'due_date': cloud['due_date'] == null
            ? null
            : _dateString(cloud['due_date']),
        'created_at': _dateString(cloud['created_at']),
        'updated_at': _dateString(cloud['updated_at']),
        'is_deleted': _deletedValue(cloud['is_deleted']),
        'sync_status': 'synced',
        'last_synced_at': _database.currentTimestamp(),
      };

      if (local == null) {
        await txn.insert('orders', {'id': id, ...values});
      } else {
        await txn.update(
          'orders',
          values,
          where: 'id = ? AND owner_uid = ?',
          whereArgs: [id, uid],
        );
      }

      // The snapshot is embedded in the Firestore order document.
      // Store it locally in the existing order_measurements table.
      if (snapshotValue is Map) {
        final snapshot = Map<String, dynamic>.from(snapshotValue);
        final snapshotMeasurements = _measurementJson(
          snapshot['measurements'] ?? snapshot['measurements_json'],
        );

        final snapshotId = _stringValue(snapshot['id'], fallback: id);

        final sourceId = _nullableString(snapshot['source_measurement_set_id']);

        String? validSourceId;

        if (sourceId != null) {
          final sourceRows = await txn.query(
            'measurement_sets',
            columns: ['id'],
            where: 'id = ? AND owner_uid = ?',
            whereArgs: [sourceId, uid],
            limit: 1,
          );

          if (sourceRows.isNotEmpty) {
            validSourceId = sourceId;
          }
        }

        final existingSnapshots = await txn.query(
          'order_measurements',
          where: 'order_id = ?',
          whereArgs: [id],
          limit: 1,
        );

        final snapshotValues = <String, Object?>{
          'id': snapshotId,
          'order_id': id,
          'source_measurement_set_id': validSourceId,
          'garment_type': _stringValue(
            snapshot['garment_type'],
            fallback: garmentType,
          ),
          'style_name': _nullableString(snapshot['style_name']),
          'unit': _stringValue(snapshot['unit'], fallback: 'cm'),
          'measurements_json': snapshotMeasurements,
          'created_at': _dateString(snapshot['created_at']),
        };

        if (existingSnapshots.isEmpty) {
          await txn.insert('order_measurements', snapshotValues);
        } else {
          await txn.update(
            'order_measurements',
            snapshotValues,
            where: 'order_id = ?',
            whereArgs: [id],
          );
        }
      }

      return true;
    });
  }

  // ---------------------------------------------------------------------------
  // CUSTOMER UPLOAD
  // ---------------------------------------------------------------------------

  Future<int> _pushCustomers(Database db, String uid) async {
    final rows = await db.query(
      'customers',
      where: 'owner_uid = ? AND sync_status = ?',
      whereArgs: [uid, 'pending'],
      orderBy: 'created_at ASC',
    );

    var uploaded = 0;

    for (var start = 0; start < rows.length; start += _batchLimit) {
      _ensureCurrentUser(uid);

      final end = (start + _batchLimit < rows.length)
          ? start + _batchLimit
          : rows.length;

      final chunk = rows.sublist(start, end);
      final batch = _firestore.batch();

      for (final row in chunk) {
        final id = _stringValue(row['id']);

        final data = <String, dynamic>{
          'name': row['name'],
          'phone': row['phone'],
          'gender': row['gender'],
          'notes': row['notes'],
          'created_at': row['created_at'],
          'updated_at': row['updated_at'],
          'is_deleted': row['is_deleted'] == 1,
        };

        final reference = _firestore
            .collection('users')
            .doc(uid)
            .collection('customers')
            .doc(id);

        batch.set(reference, data);
      }

      await batch.commit();
      _ensureCurrentUser(uid);

      await _markRowsSynced(db, 'customers', chunk, uid);

      uploaded += chunk.length;
    }

    return uploaded;
  }

  // ---------------------------------------------------------------------------
  // MEASUREMENT UPLOAD
  // ---------------------------------------------------------------------------

  Future<int> _pushMeasurements(Database db, String uid) async {
    final rows = await db.query(
      'measurement_sets',
      where: 'owner_uid = ? AND sync_status = ?',
      whereArgs: [uid, 'pending'],
      orderBy: 'created_at ASC',
    );

    var uploaded = 0;

    for (var start = 0; start < rows.length; start += _batchLimit) {
      _ensureCurrentUser(uid);

      final end = (start + _batchLimit < rows.length)
          ? start + _batchLimit
          : rows.length;

      final chunk = rows.sublist(start, end);
      final batch = _firestore.batch();
      final eligibleRows = <Map<String, dynamic>>[];

      for (final row in chunk) {
        final customerId = _stringValue(row['customer_id']);

        if (!await _customerBelongsToUser(db, customerId, uid)) {
          continue;
        }

        final id = _stringValue(row['id']);

        final data = <String, dynamic>{
          'customer_id': customerId,
          'garment_type': row['garment_type'],
          'style_name': row['style_name'],
          'unit': row['unit'],
          'measurements': jsonDecode(row['measurements_json'] as String),
          'notes': row['notes'],
          'created_at': row['created_at'],
          'updated_at': row['updated_at'],
          'is_deleted': row['is_deleted'] == 1,
        };

        final reference = _firestore
            .collection('users')
            .doc(uid)
            .collection('measurementSets')
            .doc(id);

        batch.set(reference, data);
        eligibleRows.add(row);
      }

      if (eligibleRows.isEmpty) {
        continue;
      }

      await batch.commit();
      _ensureCurrentUser(uid);

      await _markRowsSynced(db, 'measurement_sets', eligibleRows, uid);

      uploaded += eligibleRows.length;
    }

    return uploaded;
  }

  // ---------------------------------------------------------------------------
  // ORDER UPLOAD
  // ---------------------------------------------------------------------------

  Future<int> _pushOrders(Database db, String uid) async {
    final rows = await db.query(
      'orders',
      where: 'owner_uid = ? AND sync_status = ?',
      whereArgs: [uid, 'pending'],
      orderBy: 'created_at ASC',
    );

    var uploaded = 0;

    for (var start = 0; start < rows.length; start += _batchLimit) {
      _ensureCurrentUser(uid);

      final end = (start + _batchLimit < rows.length)
          ? start + _batchLimit
          : rows.length;

      final chunk = rows.sublist(start, end);
      final batch = _firestore.batch();
      final eligibleRows = <Map<String, dynamic>>[];

      for (final row in chunk) {
        final customerId = _stringValue(row['customer_id']);

        if (!await _customerBelongsToUser(db, customerId, uid)) {
          continue;
        }

        final orderId = _stringValue(row['id']);

        final snapshotRows = await db.query(
          'order_measurements',
          where: 'order_id = ?',
          whereArgs: [orderId],
          limit: 1,
        );

        Map<String, dynamic>? snapshotData;

        if (snapshotRows.isNotEmpty) {
          final snapshot = snapshotRows.first;

          snapshotData = {
            'id': snapshot['id'],
            'source_measurement_set_id': snapshot['source_measurement_set_id'],
            'garment_type': snapshot['garment_type'],
            'style_name': snapshot['style_name'],
            'unit': snapshot['unit'],
            'measurements': jsonDecode(snapshot['measurements_json'] as String),
            'created_at': snapshot['created_at'],
          };
        }

        final data = <String, dynamic>{
          'customer_id': customerId,
          'order_number': row['order_number'],
          'garment_type': row['garment_type'],
          'style_name': row['style_name'],
          'status': row['status'],
          'notes': row['notes'],
          'order_date': row['order_date'],
          'due_date': row['due_date'],
          'created_at': row['created_at'],
          'updated_at': row['updated_at'],
          'is_deleted': row['is_deleted'] == 1,
          'measurement_snapshot': snapshotData,
        };

        final reference = _firestore
            .collection('users')
            .doc(uid)
            .collection('orders')
            .doc(orderId);

        batch.set(reference, data);
        eligibleRows.add(row);
      }

      if (eligibleRows.isEmpty) {
        continue;
      }

      await batch.commit();
      _ensureCurrentUser(uid);

      await _markRowsSynced(db, 'orders', eligibleRows, uid);

      uploaded += eligibleRows.length;
    }

    return uploaded;
  }

  // ---------------------------------------------------------------------------
  // MARK SUCCESSFULLY UPLOADED ROWS
  // ---------------------------------------------------------------------------

  Future<void> _markRowsSynced(
    Database db,
    String table,
    List<Map<String, dynamic>> rows,
    String uid,
  ) async {
    final timestamp = _database.currentTimestamp();

    await db.transaction((txn) async {
      for (final row in rows) {
        // Only mark the exact version that was uploaded. If the user edited
        // it during the upload, its newer pending version remains pending.
        await txn.update(
          table,
          {'sync_status': 'synced', 'last_synced_at': timestamp},
          where: '''
            id = ?
            AND owner_uid = ?
            AND updated_at = ?
            AND sync_status = ?
          ''',
          whereArgs: [row['id'], uid, row['updated_at'], 'pending'],
        );
      }
    });
  }
}
