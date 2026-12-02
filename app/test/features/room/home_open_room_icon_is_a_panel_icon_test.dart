import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/slots.dart' show HomeAction;
import 'package:general/src/features/room/presentation/home_actions/start_live_home_action.dart' show startLiveHomeAction;

/// Owner 11-27: every icon is changed from the panel as far as we can. The «open your room» icon of the home header is the key `voice_rooms.home.open_room`: the
/// server lists it on the icons page (VoiceRooms app_icons) with the camera picture the header draws today as its default.
void main() {
  test('the home action that opens your room carries the panel icon key', () {
    final HomeAction a = startLiveHomeAction;
    expect(a.iconKey, 'voice_rooms.home.open_room');
  });

  test('the key is not in the baseline of actions without one any more', () {
    final baseline = jsonDecode(File('test/architecture/app_icons_declared_baseline.json').readAsStringSync()) as Map;
    expect(baseline.containsKey('lib/src/features/room/presentation/home_actions/start_live_home_action.dart'), isFalse);
  });
}
