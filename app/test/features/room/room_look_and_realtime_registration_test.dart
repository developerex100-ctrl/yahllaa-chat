import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/mall/look_preview.dart';
import 'package:general/src/core/realtime/realtime_event_handlers.dart';
import 'package:general/src/features/room/presentation/room_look_previews.dart';
import 'package:general/src/features/room/presentation/room_realtime_events.dart';
import 'package:general/src/features/room_boom/room_boom_module.dart';

void main() {
  setUp(() {
    Places.clear();
    realtimeEventHandlers.clear();
    registerRoomLookPreviews();
    roomRealtimeEvents.forEach(realtimeEventHandlers.register);
    realtimeEventHandlers
      ..register(roomBoomBannerEvent)
      ..register(roomBoomRewardsEvent);
  });

  test('the room draws the five looks the store asks for', () {
    final ids = Places.entries(mallLookPreviewPlace).map((p) => p.id).toSet();
    expect(ids, {
      LookPreviewKind.profileFrame,
      'special_id',
      LookPreviewKind.entrance,
      'backdrop',
      'seat_shape',
    });
  });

  test('the room owns one outside-room realtime event and the boom feature the other two', () {
    final ids = realtimeEventHandlers.all.map((h) => h.id).toSet();
    expect(ids,
        {'end_room_boom', 'zego_feature', 'room_boom_rewards'});
  });

  test('an event reaches its handler outside a room', () {
    expect(
        dispatchRealtimeEvent('end_room_boom', <String, dynamic>{}, inSession: false),
        isTrue);
    expect(
        dispatchRealtimeEvent('zego_feature', <String, dynamic>{}, inSession: false),
        isTrue);
  });

  test('the in-room copy wins: same room dropped, other room kept', () {
    final payload = {
      'endData': {'room_id': 7}
    };
    expect(
        dispatchRealtimeEvent('end_room_boom', payload,
            inSession: true, currentSessionId: '7'),
        isFalse);
    expect(
        dispatchRealtimeEvent('end_room_boom', <String, dynamic>{},
            inSession: true, currentSessionId: '7'),
        isTrue);
  });

  test('room_boom_rewards is dropped whenever the viewer is in a room', () {
    expect(
        dispatchRealtimeEvent('room_boom_rewards', <String, dynamic>{},
            inSession: true, currentSessionId: '1'),
        isFalse);
  });

  test('an event nobody registered is not handled', () {
    expect(dispatchRealtimeEvent('nope', null, inSession: false), isFalse);
  });
}
