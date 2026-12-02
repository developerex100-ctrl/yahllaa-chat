import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The room's keep-alive notification is drawn by the room_native plugin, which
// cannot name the app's R: it must look the app's stat icon up by name, or the
// status bar shows a white square.
void main() {
  test('the room foreground service uses the app stat icon', () {
    final service = File(
      'packages/room/room_native/android/src/main/kotlin/com/utd/room_native/RoomForegroundService.kt',
    ).readAsStringSync();
    expect(
      service,
      contains('getIdentifier("ic_stat_notification", "drawable", packageName)'),
    );
    expect(service, contains('.setSmallIcon(icon)'));
  });
}
