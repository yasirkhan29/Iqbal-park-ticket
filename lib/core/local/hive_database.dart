import 'package:hive_flutter/hive_flutter.dart';

import 'hive_boxes.dart';

/// Boots Hive and opens every box the app needs.
class HiveDatabase {
  HiveDatabase._();

  static bool _ready = false;

  static bool get isReady => _ready;

  static Future<void> init() async {
    if (_ready) return;
    await Hive.initFlutter();
    await Future.wait(<Future<Box<dynamic>>>[
      Hive.openBox<dynamic>(HiveBoxes.orders),
      Hive.openBox<dynamic>(HiveBoxes.bookings),
      Hive.openBox<dynamic>(HiveBoxes.rides),
      Hive.openBox<dynamic>(HiveBoxes.closings),
      Hive.openBox<dynamic>(HiveBoxes.reports),
      Hive.openBox<dynamic>(HiveBoxes.foodMenu),
      Hive.openBox<dynamic>(HiveBoxes.users),
      Hive.openBox<dynamic>(HiveBoxes.settings),
      Hive.openBox<dynamic>(HiveBoxes.syncOutbox),
      Hive.openBox<dynamic>(HiveBoxes.meta),
      Hive.openBox<dynamic>(HiveBoxes.branches),
      Hive.openBox<dynamic>(HiveBoxes.items),
    ]);
    _ready = true;
  }

  static Box<dynamic> box(String name) => Hive.box<dynamic>(name);
}
