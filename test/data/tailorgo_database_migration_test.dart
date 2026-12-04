import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../lib/data/local/tailorgo_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temporaryDirectory;

  setUpAll(() {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;
  });

  Future<TailorGoDatabase> createIsolatedDatabase(String name) async {
    final path = p.join(temporaryDirectory.path, name);
    final database = TailorGoDatabase.forTesting(path);
    await database.initialize();
    return database;
  }

  setUp(() async {
    temporaryDirectory =
        await Directory.systemTemp.createTemp('tailorgo_db_tests_');
  });

  tearDown(() async {
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  group('TailorGo database v1 to v2 migration', () {
    test('preserves v1 records and leaves their owners unassigned', () async {
      final path = p.join(temporaryDirectory.path, 'migration_v1.db');

      final oldDatabase = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE customers (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                is_deleted INTEGER NOT NULL DEFAULT 0,
                sync_status TEXT NOT NULL DEFAULT 'pending'
              )
            ''');

            await db.execute('''
              CREATE TABLE measurement_sets (
                id TEXT PRIMARY KEY,
                customer_id TEXT NOT NULL,
                garment_type TEXT NOT NULL,
                style_name TEXT NOT NULL,
                unit TEXT NOT NULL DEFAULT 'cm',
                measurements_json TEXT NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                is_deleted INTEGER NOT NULL DEFAULT 0,
                sync_status TEXT NOT NULL DEFAULT 'pending'
              )
            ''');

            await db.execute('''
              CREATE TABLE orders (
                id TEXT PRIMARY KEY,
                customer_id TEXT NOT NULL,
                garment_type TEXT NOT NULL,
                status TEXT NOT NULL DEFAULT 'new',
                order_date TEXT NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                is_deleted INTEGER NOT NULL DEFAULT 0,
                sync_status TEXT NOT NULL DEFAULT 'pending'
              )
            ''');

            await db.insert('customers', {
              'id': 'legacy-customer',
              'name': 'Legacy Customer',
              'created_at': '2026-01-01T00:00:00.000Z',
              'updated_at': '2026-01-01T00:00:00.000Z',
            });

            await db.insert('measurement_sets', {
              'id': 'legacy-measurement',
              'customer_id': 'legacy-customer',
              'garment_type': 'Men Shirt',
              'style_name': 'Classic',
              'measurements_json': '{"chest": 100}',
              'created_at': '2026-01-01T00:00:00.000Z',
              'updated_at': '2026-01-01T00:00:00.000Z',
            });

            await db.insert('orders', {
              'id': 'legacy-order',
              'customer_id': 'legacy-customer',
              'garment_type': 'Men Shirt',
              'order_date': '2026-01-01',
              'created_at': '2026-01-01T00:00:00.000Z',
              'updated_at': '2026-01-01T00:00:00.000Z',
            });
          },
        ),
      );
      await oldDatabase.close();

      final migratedDatabase =
          TailorGoDatabase.forTesting(path);
      addTearDown(migratedDatabase.closeForTesting);

      await migratedDatabase.initialize();
      final db = await migratedDatabase.database;

      expect(await db.getVersion(), TailorGoDatabase.databaseVersion);

      final customer = await db.query(
        'customers',
        where: 'id = ?',
        whereArgs: ['legacy-customer'],
      );
      final measurement = await db.query(
        'measurement_sets',
        where: 'id = ?',
        whereArgs: ['legacy-measurement'],
      );
      final order = await db.query(
        'orders',
        where: 'id = ?',
        whereArgs: ['legacy-order'],
      );

      expect(customer, hasLength(1));
      expect(customer.single['name'], 'Legacy Customer');
      expect(customer.single['owner_uid'], isNull);

      expect(measurement, hasLength(1));
      expect(measurement.single['owner_uid'], isNull);

      expect(order, hasLength(1));
      expect(order.single['owner_uid'], isNull);

      expect(
        await migratedDatabase.getUnassignedRecordCounts(),
        {
          'customers': 1,
          'measurements': 1,
          'orders': 1,
        },
      );

      final ownerIndexes = await db.rawQuery('''
        SELECT name
        FROM sqlite_master
        WHERE type = 'index'
          AND name IN (
            'idx_customers_owner_uid',
            'idx_measurements_owner_uid',
            'idx_orders_owner_uid'
          )
      ''');

      expect(ownerIndexes, hasLength(3));
    });
  });

  group('Explicit local-record ownership claim', () {
    test('claims unassigned records but preserves another account records',
        () async {
      final database =
          await createIsolatedDatabase('ownership_claim.db');
      addTearDown(database.closeForTesting);

      final customerId = await database.createCustomer(
        name: 'Unassigned Customer',
        gender: 'male',
      );

      final measurementId = await database.createMeasurementSet(
        customerId: customerId,
        garmentType: 'Men Shirt',
        styleName: 'Classic',
        measurements: {'chest': 100},
      );

      final orderId = await database.createOrder(
        customerId: customerId,
        garmentType: 'Men Shirt',
        styleName: 'Classic',
        orderDate: '2026-11-30',
        measurements: {'chest': 100},
      );

      final otherCustomerId = await database.createCustomer(
        name: 'Other Account Customer',
        gender: 'female',
      );

      final db = await database.database;
      await db.update(
        'customers',
        {'owner_uid': 'another-account'},
        where: 'id = ?',
        whereArgs: [otherCustomerId],
      );

      final result =
          await database.claimUnassignedRecordsForOwner('my-account');

      expect(result, {
        'customers': 1,
        'measurements': 1,
        'orders': 1,
      });

      final claimedCustomer = await db.query(
        'customers',
        where: 'id = ?',
        whereArgs: [customerId],
      );
      final otherCustomer = await db.query(
        'customers',
        where: 'id = ?',
        whereArgs: [otherCustomerId],
      );
      final claimedMeasurement = await db.query(
        'measurement_sets',
        where: 'id = ?',
        whereArgs: [measurementId],
      );
      final claimedOrder = await db.query(
        'orders',
        where: 'id = ?',
        whereArgs: [orderId],
      );

      expect(claimedCustomer.single['owner_uid'], 'my-account');
      expect(otherCustomer.single['owner_uid'], 'another-account');
      expect(claimedMeasurement.single['owner_uid'], 'my-account');
      expect(claimedOrder.single['owner_uid'], 'my-account');

      expect(
        await database.getUnassignedRecordCounts(),
        {
          'customers': 0,
          'measurements': 0,
          'orders': 0,
        },
      );
    });

    test('rejects ownership conflicts without partially claiming records',
        () async {
      final database =
          await createIsolatedDatabase('ownership_conflict.db');
      addTearDown(database.closeForTesting);

      final normalCustomerId = await database.createCustomer(
        name: 'Unassigned Customer',
        gender: 'male',
      );

      final conflictCustomerId = await database.createCustomer(
        name: 'Conflicting Customer',
        gender: 'female',
      );

      final conflictMeasurementId =
          await database.createMeasurementSet(
        customerId: conflictCustomerId,
        garmentType: 'Dress',
        styleName: 'Formal',
        measurements: {'chest': 90},
      );

      final db = await database.database;

      await db.update(
        'measurement_sets',
        {'owner_uid': 'different-account'},
        where: 'id = ?',
        whereArgs: [conflictMeasurementId],
      );

      await expectLater(
        database.claimUnassignedRecordsForOwner('my-account'),
        throwsA(isA<StateError>()),
      );

      final normalCustomer = await db.query(
        'customers',
        where: 'id = ?',
        whereArgs: [normalCustomerId],
      );
      final conflictCustomer = await db.query(
        'customers',
        where: 'id = ?',
        whereArgs: [conflictCustomerId],
      );
      final conflictMeasurement = await db.query(
        'measurement_sets',
        where: 'id = ?',
        whereArgs: [conflictMeasurementId],
      );

      // The transaction must roll back the attempted customer claims.
      expect(normalCustomer.single['owner_uid'], isNull);
      expect(conflictCustomer.single['owner_uid'], isNull);

      // The conflicting child owner is preserved, not overwritten.
      expect(
        conflictMeasurement.single['owner_uid'],
        'different-account',
      );
    });

    test('rejects an empty account UID', () async {
      final database =
          await createIsolatedDatabase('empty_uid.db');
      addTearDown(database.closeForTesting);

      await expectLater(
        database.claimUnassignedRecordsForOwner('   '),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
