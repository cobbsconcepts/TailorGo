import 'package:flutter/foundation.dart';

class SyncRefreshNotifier {
  SyncRefreshNotifier._();

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static void notifySyncCompleted() {
    revision.value++;
  }
}
