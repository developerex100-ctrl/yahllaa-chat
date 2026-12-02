import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/components/utd_stream/start_live_port.dart';
import 'package:general/src/core/base/user_cache_invalidation.dart';
import 'package:general/src/features/live/live_module.dart';
import 'package:general/src/features/room/room_module.dart';
import 'package:get_it/get_it.dart';

/// What the room and live modules install into the base ports (split out of
/// core/ports_test, which now tests the ports alone).
void main() {
  // RoomModule installs the PiP method-channel handler, which needs the binding (the app has it from runApp).
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    UserCacheInvalidation.clear();
    StartLivePort.clear();
    // RoomModule registers its slots on every call; start each test clean.
    Places.clear();
  });

    test('the room module listens', () {
      RoomModule().registerDependencies(GetIt.asNewInstance());
      expect(UserCacheInvalidation.hasListeners, isTrue);
    });

    test('the live module provides it and the chooser; the room does not', () {
      RoomModule().registerDependencies(GetIt.asNewInstance());
      expect(StartLivePort.available, isFalse);
      expect(StartLivePort.hasChooser, isFalse);

      LiveModule().registerDependencies(GetIt.asNewInstance());
      expect(StartLivePort.available, isTrue);
      expect(StartLivePort.hasChooser, isTrue);
    });
}
