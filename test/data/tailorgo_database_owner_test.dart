import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:tailor_go/data/local/tailorgo_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temporaryDirectory;
  late TailorGoDatabase databaseManager;
  String? activeUid;

  setUpAll(() {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'tailorgo_owner_tests_',
    );
    activeUid = null;
    databaseManager = TailorGoDatabase.forTesting(
      p.join(temporaryDirectory.path, 'owner_scope.db'),
      ownerUidProvider: () => activeUid,
    );
    await databaseManager.initialize();
  });

  tearDown(() async {
    await databaseManager.closeForTesting();
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  group('TailorGo database account ownership', () {
    test(
      'guest, account A and account B see only their own customers',
      () async {
        final guestCustomerId = await databaseManager.createCustomer(
          name: 'Guest Customer',
          gender: 'Female',
        );

        activeUid = 'account-a';
        final accountACustomerId = await databaseManager.createCustomer(
          name: 'Account A Customer',
          gender: 'Male',
        );

        activeUid = 'account-b';
        final accountBCustomerId = await databaseManager.createCustomer(
          name: 'Account B Customer',
          gender: 'Female',
        );

        expect((await databaseManager.getCustomers()).map((row) => row['id']), [
          accountBCustomerId,
        ]);
        expect(await databaseManager.getCustomerById(guestCustomerId), isNull);
        expect(
          await databaseManager.getCustomerById(accountACustomerId),
          isNull,
        );

        activeUid = 'account-a';
        expect((await databaseManager.getCustomers()).map((row) => row['id']), [
          accountACustomerId,
        ]);

        activeUid = null;
        expect((await databaseManager.getCustomers()).map((row) => row['id']), [
          guestCustomerId,
        ]);
      },
    );

    test(
      'new customers, measurements and orders inherit the active UID',
      () async {
        activeUid = 'account-a';
        final customerId = await databaseManager.createCustomer(
          name: 'A Customer',
          gender: 'Male',
        );

        final measurementSetId = await databaseManager.createMeasurementSet(
          customerId: customerId,
          garmentType: 'Men Shirt',
          styleName: 'Classic',
          measurements: {'chest': 100.0, 'waist': 90.0},
        );

        final orderId = await databaseManager.createOrder(
          customerId: customerId,
          garmentType: 'Men Shirt',
          orderDate: '2026-11-30',
          measurementSetId: measurementSetId,
        );

        final db = await databaseManager.database;
        final customer = (await db.query(
          'customers',
          where: 'id = ?',
          whereArgs: [customerId],
        )).single;
        final measurement = (await db.query(
          'measurement_sets',
          where: 'id = ?',
          whereArgs: [measurementSetId],
        )).single;
        final order = (await db.query(
          'orders',
          where: 'id = ?',
          whereArgs: [orderId],
        )).single;

        expect(customer['owner_uid'], 'account-a');
        expect(measurement['owner_uid'], 'account-a');
        expect(order['owner_uid'], 'account-a');

        final snapshot = await databaseManager.getOrderMeasurementSnapshot(
          orderId,
        );
        expect(snapshot, isNotNull);
        expect(snapshot!['measurements'], {'chest': 100.0, 'waist': 90.0});
      },
    );

    test(
      'another account cannot read, update or delete owned records',
      () async {
        activeUid = 'account-a';
        final customerId = await databaseManager.createCustomer(
          name: 'Private Customer',
          gender: 'Female',
        );
        final measurementSetId = await databaseManager.createMeasurementSet(
          customerId: customerId,
          garmentType: 'Women Dress',
          styleName: 'Everyday',
          measurements: {'chest': 90.0, 'waist': 72.0},
        );
        final orderId = await databaseManager.createOrder(
          customerId: customerId,
          garmentType: 'Women Dress',
          orderDate: '2026-11-30',
          measurementSetId: measurementSetId,
        );

        activeUid = 'account-b';

        expect(await databaseManager.getCustomerById(customerId), isNull);
        expect(
          await databaseManager.getMeasurementSetById(measurementSetId),
          isNull,
        );
        expect(await databaseManager.getOrderById(orderId), isNull);
        expect(
          await databaseManager.getOrderMeasurementSnapshot(orderId),
          isNull,
        );

        expect(
          await databaseManager.updateCustomer(
            customerId: customerId,
            name: 'Changed by B',
          ),
          0,
        );
        expect(
          await databaseManager.updateMeasurementSet(
            measurementSetId: measurementSetId,
            garmentType: 'Women Dress',
            styleName: 'Changed by B',
            measurements: {'chest': 1.0},
          ),
          0,
        );
        expect(
          await databaseManager.softDeleteMeasurementSet(measurementSetId),
          0,
        );
        expect(
          await databaseManager.updateOrderStatus(
            orderId: orderId,
            status: 'ready',
          ),
          0,
        );
        expect(await databaseManager.softDeleteOrder(orderId), 0);

        await expectLater(
          databaseManager.createMeasurementSet(
            customerId: customerId,
            garmentType: 'Women Dress',
            styleName: 'Cross-account attempt',
            measurements: {'chest': 90.0},
          ),
          throwsA(isA<StateError>()),
        );

        await expectLater(
          databaseManager.createOrder(
            customerId: customerId,
            garmentType: 'Women Dress',
            orderDate: '2026-11-30',
            measurements: {'chest': 90.0},
            styleName: 'Cross-account attempt',
          ),
          throwsA(isA<StateError>()),
        );

        final db = await databaseManager.database;
        final unchangedCustomer = (await db.query(
          'customers',
          where: 'id = ?',
          whereArgs: [customerId],
        )).single;
        expect(unchangedCustomer['name'], 'Private Customer');
        expect(unchangedCustomer['owner_uid'], 'account-a');
      },
    );
  });
}
