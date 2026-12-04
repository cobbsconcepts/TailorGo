
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:tailor_go/data/local/tailorgo_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TailorGoDatabase databaseManager;
  late String customerId;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    databaseManager = TailorGoDatabase.instance;
    await databaseManager.initialize();
  });

  setUp(() async {
    final uniqueName =
        'Measurement Test ${DateTime.now().microsecondsSinceEpoch}';

    customerId = await databaseManager.createCustomer(
      name: uniqueName,
      gender: 'Female',
    );
  });

  group('TailorGo local database', () {
    test('opens and creates all five tables', () async {
      final db = await databaseManager.database;

      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master "
        "WHERE type = 'table' ORDER BY name",
      );

      final tableNames = tables
          .map((row) => row['name'] as String)
          .toSet();

      expect(
        tableNames,
        containsAll([
          'customers',
          'measurement_sets',
          'orders',
          'order_measurements',
          'app_settings',
        ]),
      );

      expect(databaseManager.newId(), isNotEmpty);
      expect(databaseManager.currentTimestamp(), isNotEmpty);
    });

    test('creates and retrieves a measurement set', () async {
      final measurementSetId =
          await databaseManager.createMeasurementSet(
        customerId: customerId,
        garmentType: 'Women\'s Dress',
        styleName: 'Long Sleeve',
        measurements: {
          'shoulder': 38.0,
          'chest': 92.0,
          'waist': 76.0,
          'dress_length': 105.0,
        },
        unit: 'cm',
        notes: 'Test measurement set',
      );

      expect(measurementSetId, isNotEmpty);

      final measurementSet =
          await databaseManager.getMeasurementSetById(
        measurementSetId,
      );

      expect(measurementSet, isNotNull);
      expect(measurementSet!['id'], measurementSetId);
      expect(measurementSet['customer_id'], customerId);
      expect(measurementSet['garment_type'], 'Women\'s Dress');
      expect(measurementSet['style_name'], 'Long Sleeve');
      expect(measurementSet['unit'], 'cm');
      expect(measurementSet['notes'], 'Test measurement set');

      expect(
        measurementSet['measurements'],
        {
          'shoulder': 38.0,
          'chest': 92.0,
          'waist': 76.0,
          'dress_length': 105.0,
        },
      );

      expect(
        measurementSet['measurements_json'],
        contains('chest'),
      );
    });

    test('allows multiple measurement sets for one customer', () async {
      await databaseManager.createMeasurementSet(
        customerId: customerId,
        garmentType: 'Women\'s Dress',
        styleName: 'Long Sleeve',
        measurements: {
          'chest': 92.0,
          'waist': 76.0,
        },
      );

      await databaseManager.createMeasurementSet(
        customerId: customerId,
        garmentType: 'Trousers',
        styleName: 'Straight Leg',
        measurements: {
          'waist': 76.0,
          'hip': 98.0,
          'trouser_length': 100.0,
        },
      );

      final measurementSets =
          await databaseManager.getMeasurementSetsForCustomer(
        customerId,
      );

      expect(measurementSets, hasLength(2));

      final garmentTypes = measurementSets
          .map((set) => set['garment_type'])
          .toSet();

      expect(
        garmentTypes,
        containsAll([
          'Women\'s Dress',
          'Trousers',
        ]),
      );
    });

    test('updates a measurement set without changing its identity',
        () async {
      final measurementSetId =
          await databaseManager.createMeasurementSet(
        customerId: customerId,
        garmentType: 'Men\'s Shirt',
        styleName: 'Regular Fit',
        measurements: {
          'chest': 100.0,
          'waist': 90.0,
        },
      );

      final original =
          await databaseManager.getMeasurementSetById(
        measurementSetId,
      );

      expect(original, isNotNull);

      final rowsUpdated =
          await databaseManager.updateMeasurementSet(
        measurementSetId: measurementSetId,
        garmentType: 'Men\'s Shirt',
        styleName: 'Slim Fit',
        measurements: {
          'chest': 102.0,
          'waist': 88.0,
          'sleeve': 62.0,
        },
        unit: 'cm',
        notes: 'Updated measurements',
      );

      expect(rowsUpdated, 1);

      final updated =
          await databaseManager.getMeasurementSetById(
        measurementSetId,
      );

      expect(updated, isNotNull);
      expect(updated!['id'], measurementSetId);
      expect(updated['customer_id'], customerId);
      expect(updated['created_at'], original!['created_at']);
      expect(updated['style_name'], 'Slim Fit');
      expect(updated['notes'], 'Updated measurements');

      expect(
        updated['measurements'],
        {
          'chest': 102.0,
          'waist': 88.0,
          'sleeve': 62.0,
        },
      );
    });

    test('soft-deletes a measurement set', () async {
      final measurementSetId =
          await databaseManager.createMeasurementSet(
        customerId: customerId,
        garmentType: 'Skirt',
        styleName: 'Straight Skirt',
        measurements: {
          'waist': 72.0,
          'hip': 96.0,
          'length': 60.0,
        },
      );

      final rowsUpdated =
          await databaseManager.softDeleteMeasurementSet(
        measurementSetId,
      );

      expect(rowsUpdated, 1);

      final deletedSet =
          await databaseManager.getMeasurementSetById(
        measurementSetId,
      );

      expect(deletedSet, isNull);

      final customerSets =
          await databaseManager.getMeasurementSetsForCustomer(
        customerId,
      );

      expect(
        customerSets.any((set) => set['id'] == measurementSetId),
        isFalse,
      );

      final db = await databaseManager.database;

      final storedRows = await db.query(
        'measurement_sets',
        where: 'id = ?',
        whereArgs: [measurementSetId],
      );

      expect(storedRows, hasLength(1));
      expect(storedRows.first['is_deleted'], 1);
    });

    test('rejects empty measurement data', () async {
      await expectLater(
        databaseManager.createMeasurementSet(
          customerId: customerId,
          garmentType: 'Trousers',
          styleName: 'Straight Leg',
          measurements: {},
        ),
        throwsArgumentError,
      );
    });

    test('rejects an invalid measurement unit', () async {
      await expectLater(
        databaseManager.createMeasurementSet(
          customerId: customerId,
          garmentType: 'Trousers',
          styleName: 'Straight Leg',
          measurements: {
            'waist': 80.0,
          },
          unit: 'meters',
        ),
        throwsArgumentError,
      );
    });

    test('rejects blank garment and style names', () async {
      await expectLater(
        databaseManager.createMeasurementSet(
          customerId: customerId,
          garmentType: ' ',
          styleName: 'Straight Leg',
          measurements: {
            'waist': 80.0,
          },
        ),
        throwsArgumentError,
      );

      await expectLater(
        databaseManager.createMeasurementSet(
          customerId: customerId,
          garmentType: 'Trousers',
          styleName: ' ',
          measurements: {
            'waist': 80.0,
          },
        ),
        throwsArgumentError,
      );
    });

    test('rejects a measurement set for a non-existent customer',
        () async {
      await expectLater(
        databaseManager.createMeasurementSet(
          customerId: 'customer-that-does-not-exist',
          garmentType: 'Trousers',
          styleName: 'Straight Leg',
          measurements: {
            'waist': 80.0,
          },
        ),
        throwsA(anything),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // ORDER TESTS
  // ---------------------------------------------------------------------------

  group('Order management', () {
    const orderDate = '2026-11-28';
    const dueDate = '2026-12-15';

    test('creates an order using saved measurements', () async {
      final measurementSetId =
          await databaseManager.createMeasurementSet(
        customerId: customerId,
        garmentType: 'Women\'s Dress',
        styleName: 'Long Sleeve',
        measurements: {
          'shoulder': 38.0,
          'bust': 92.0,
          'waist': 76.0,
          'dress_length': 105.0,
        },
        unit: 'cm',
      );

      final orderId = await databaseManager.createOrder(
        customerId: customerId,
        garmentType: 'Women\'s Dress',
        orderDate: orderDate,
        dueDate: dueDate,
        measurementSetId: measurementSetId,
        notes: 'Customer prefers a fitted dress.',
      );

      expect(orderId, isNotEmpty);

      final order = await databaseManager.getOrderById(orderId);

      expect(order, isNotNull);
      expect(order!['id'], orderId);
      expect(order['customer_id'], customerId);
      expect(order['customer_name'], isNotEmpty);
      expect(order['garment_type'], 'Women\'s Dress');
      expect(order['style_name'], 'Long Sleeve');
      expect(order['status'], 'new');
      expect(order['notes'], 'Customer prefers a fitted dress.');
      expect(order['due_date'], startsWith(dueDate));

      final snapshot =
          order['measurement_snapshot'] as Map<String, dynamic>;

      expect(snapshot['source_measurement_set_id'], measurementSetId);
      expect(snapshot['garment_type'], 'Women\'s Dress');
      expect(snapshot['style_name'], 'Long Sleeve');
      expect(snapshot['unit'], 'cm');

      expect(
        snapshot['measurements'],
        {
          'shoulder': 38.0,
          'bust': 92.0,
          'waist': 76.0,
          'dress_length': 105.0,
        },
      );
    });

    test('creates an order using newly supplied measurements', () async {
      final orderId = await databaseManager.createOrder(
        customerId: customerId,
        garmentType: 'Trousers',
        styleName: 'Straight Leg',
        orderDate: orderDate,
        dueDate: dueDate,
        measurements: {
          'waist': 80.0,
          'hip': 100.0,
          'inseam': 78.0,
          'outseam': 105.0,
        },
        unit: 'cm',
      );

      final order = await databaseManager.getOrderById(orderId);

      expect(order, isNotNull);
      expect(order!['garment_type'], 'Trousers');
      expect(order['style_name'], 'Straight Leg');

      final snapshot =
          order['measurement_snapshot'] as Map<String, dynamic>;

      expect(snapshot['source_measurement_set_id'], isNull);
      expect(snapshot['garment_type'], 'Trousers');
      expect(snapshot['style_name'], 'Straight Leg');

      expect(
        snapshot['measurements'],
        {
          'waist': 80.0,
          'hip': 100.0,
          'inseam': 78.0,
          'outseam': 105.0,
        },
      );
    });

    test('order snapshot is unchanged when original measurements are edited',
        () async {
      final originalMeasurements = {
        'chest': 100.0,
        'waist': 90.0,
        'sleeve': 60.0,
      };

      final measurementSetId =
          await databaseManager.createMeasurementSet(
        customerId: customerId,
        garmentType: 'Men\'s Shirt',
        styleName: 'Regular Fit',
        measurements: originalMeasurements,
      );

      final orderId = await databaseManager.createOrder(
        customerId: customerId,
        garmentType: 'Men\'s Shirt',
        orderDate: orderDate,
        measurementSetId: measurementSetId,
      );

      await databaseManager.updateMeasurementSet(
        measurementSetId: measurementSetId,
        garmentType: 'Men\'s Shirt',
        styleName: 'Slim Fit',
        measurements: {
          'chest': 105.0,
          'waist': 85.0,
          'sleeve': 63.0,
        },
      );

      final updatedSource =
          await databaseManager.getMeasurementSetById(
        measurementSetId,
      );

      expect(updatedSource!['style_name'], 'Slim Fit');

      final snapshot =
          await databaseManager.getOrderMeasurementSnapshot(orderId);

      expect(snapshot, isNotNull);
      expect(snapshot!['style_name'], 'Regular Fit');

      expect(
        snapshot['measurements'],
        originalMeasurements,
      );
    });

    test('order snapshot survives soft-deletion of original measurements',
        () async {
      final measurementSetId =
          await databaseManager.createMeasurementSet(
        customerId: customerId,
        garmentType: 'Skirt',
        styleName: 'Straight Skirt',
        measurements: {
          'waist': 72.0,
          'hip': 96.0,
          'length': 60.0,
        },
      );

      final orderId = await databaseManager.createOrder(
        customerId: customerId,
        garmentType: 'Skirt',
        orderDate: orderDate,
        measurementSetId: measurementSetId,
      );

      await databaseManager.softDeleteMeasurementSet(
        measurementSetId,
      );

      final deletedSource =
          await databaseManager.getMeasurementSetById(
        measurementSetId,
      );

      expect(deletedSource, isNull);

      final snapshot =
          await databaseManager.getOrderMeasurementSnapshot(orderId);

      expect(snapshot, isNotNull);
      expect(
        snapshot!['measurements'],
        {
          'waist': 72.0,
          'hip': 96.0,
          'length': 60.0,
        },
      );

      expect(snapshot['source_measurement_set_id'], measurementSetId);
    });

    test('retrieves and filters orders', () async {
      final firstOrderId = await databaseManager.createOrder(
        customerId: customerId,
        garmentType: 'Women\'s Dress',
        styleName: 'Evening Dress',
        orderDate: orderDate,
        measurements: {
          'bust': 92.0,
          'waist': 76.0,
        },
      );

      final secondOrderId = await databaseManager.createOrder(
        customerId: customerId,
        garmentType: 'Trousers',
        styleName: 'Straight Leg',
        orderDate: orderDate,
        measurements: {
          'waist': 80.0,
          'hip': 100.0,
        },
      );

      final allOrders = await databaseManager.getOrders();

      expect(
        allOrders.map((order) => order['id']),
        containsAll([
          firstOrderId,
          secondOrderId,
        ]),
      );

      final customerOrders = await databaseManager.getOrders(
        customerId: customerId,
      );

      expect(customerOrders, hasLength(2));

      final dressOrders = await databaseManager.getOrders(
        customerId: customerId,
        status: 'new',
      );

      expect(dressOrders, hasLength(2));
    });

    test('updates an order status', () async {
      final orderId = await databaseManager.createOrder(
        customerId: customerId,
        garmentType: 'Men\'s Shirt',
        styleName: 'Regular Fit',
        orderDate: orderDate,
        measurements: {
          'chest': 100.0,
          'waist': 90.0,
        },
      );

      final rowsUpdated = await databaseManager.updateOrderStatus(
        orderId: orderId,
        status: 'in_progress',
      );

      expect(rowsUpdated, 1);

      final order = await databaseManager.getOrderById(orderId);

      expect(order, isNotNull);
      expect(order!['status'], 'in_progress');
    });

    test('updates order details without changing its snapshot', () async {
      final orderId = await databaseManager.createOrder(
        customerId: customerId,
        garmentType: 'Trousers',
        styleName: 'Straight Leg',
        orderDate: orderDate,
        measurements: {
          'waist': 80.0,
          'hip': 100.0,
        },
      );

      final rowsUpdated = await databaseManager.updateOrderDetails(
        orderId: orderId,
        dueDate: dueDate,
        notes: 'Customer will collect in the afternoon.',
      );

      expect(rowsUpdated, 1);

      final order = await databaseManager.getOrderById(orderId);

      expect(order!['due_date'], startsWith(dueDate));
      expect(
        order['notes'],
        'Customer will collect in the afternoon.',
      );

      expect(
        (order['measurement_snapshot'] as Map)['measurements'],
        {
          'waist': 80.0,
          'hip': 100.0,
        },
      );
    });

    test('soft-deletes an order without deleting its stored snapshot',
        () async {
      final orderId = await databaseManager.createOrder(
        customerId: customerId,
        garmentType: 'Skirt',
        styleName: 'Straight Skirt',
        orderDate: orderDate,
        measurements: {
          'waist': 72.0,
          'hip': 96.0,
        },
      );

      final rowsUpdated =
          await databaseManager.softDeleteOrder(orderId);

      expect(rowsUpdated, 1);

      final deletedOrder =
          await databaseManager.getOrderById(orderId);

      expect(deletedOrder, isNull);

      final db = await databaseManager.database;

      final storedOrders = await db.query(
        'orders',
        where: 'id = ?',
        whereArgs: [orderId],
      );

      expect(storedOrders, hasLength(1));
      expect(storedOrders.first['is_deleted'], 1);

      final storedSnapshots = await db.query(
        'order_measurements',
        where: 'order_id = ?',
        whereArgs: [orderId],
      );

      expect(storedSnapshots, hasLength(1));
    });

    test('rejects an order with a non-existent customer', () async {
      await expectLater(
        databaseManager.createOrder(
          customerId: 'customer-that-does-not-exist',
          garmentType: 'Trousers',
          styleName: 'Straight Leg',
          orderDate: orderDate,
          measurements: {
            'waist': 80.0,
          },
        ),
        throwsA(anything),
      );
    });

    test('rejects an order without measurements', () async {
      await expectLater(
        databaseManager.createOrder(
          customerId: customerId,
          garmentType: 'Trousers',
          styleName: 'Straight Leg',
          orderDate: orderDate,
        ),
        throwsArgumentError,
      );
    });

    test('rejects an order with both measurement sources', () async {
      final measurementSetId =
          await databaseManager.createMeasurementSet(
        customerId: customerId,
        garmentType: 'Trousers',
        styleName: 'Straight Leg',
        measurements: {
          'waist': 80.0,
        },
      );

      await expectLater(
        databaseManager.createOrder(
          customerId: customerId,
          garmentType: 'Trousers',
          orderDate: orderDate,
          measurementSetId: measurementSetId,
          measurements: {
            'waist': 80.0,
          },
        ),
        throwsArgumentError,
      );
    });

    test('rejects measurements belonging to another customer', () async {
      final otherCustomerId =
          await databaseManager.createCustomer(
        name: 'Another Customer ${DateTime.now().microsecondsSinceEpoch}',
        gender: 'Male',
      );

      final measurementSetId =
          await databaseManager.createMeasurementSet(
        customerId: otherCustomerId,
        garmentType: 'Trousers',
        styleName: 'Straight Leg',
        measurements: {
          'waist': 80.0,
        },
      );

      await expectLater(
        databaseManager.createOrder(
          customerId: customerId,
          garmentType: 'Trousers',
          orderDate: orderDate,
          measurementSetId: measurementSetId,
        ),
        throwsA(anything),
      );
    });

    test('rejects saved measurements for a different garment', () async {
      final measurementSetId =
          await databaseManager.createMeasurementSet(
        customerId: customerId,
        garmentType: 'Trousers',
        styleName: 'Straight Leg',
        measurements: {
          'waist': 80.0,
        },
      );

      await expectLater(
        databaseManager.createOrder(
          customerId: customerId,
          garmentType: 'Women\'s Dress',
          orderDate: orderDate,
          measurementSetId: measurementSetId,
        ),
        throwsArgumentError,
      );
    });

    test('rejects invalid order dates and measurement units', () async {
      await expectLater(
        databaseManager.createOrder(
          customerId: customerId,
          garmentType: 'Trousers',
          styleName: 'Straight Leg',
          orderDate: 'not-a-date',
          measurements: {
            'waist': 80.0,
          },
        ),
        throwsArgumentError,
      );

      await expectLater(
        databaseManager.createOrder(
          customerId: customerId,
          garmentType: 'Trousers',
          styleName: 'Straight Leg',
          orderDate: orderDate,
          measurements: {
            'waist': 80.0,
          },
          unit: 'meters',
        ),
        throwsArgumentError,
      );
    });

    test('rejects an invalid order status', () async {
      final orderId = await databaseManager.createOrder(
        customerId: customerId,
        garmentType: 'Trousers',
        styleName: 'Straight Leg',
        orderDate: orderDate,
        measurements: {
          'waist': 80.0,
        },
      );

      await expectLater(
        databaseManager.updateOrderStatus(
          orderId: orderId,
          status: 'cancelled',
        ),
        throwsArgumentError,
      );
    });
  });
}
