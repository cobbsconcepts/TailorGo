
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:tailor_go/data/local/tailorgo_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('TailorGo local database', () {
    test('opens and creates all five tables', () async {
      final databaseManager = TailorGoDatabase.instance;

      await databaseManager.initialize();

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
  });
}
