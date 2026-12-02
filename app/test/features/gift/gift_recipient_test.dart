import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/live/presentation/live_gift_transport.dart';
import 'package:general/src/features/live/presentation/live_room_data.dart';

/// E14-4 (#352): the gift picker's recipients are a plain value of the base,
/// not a room kit's participant.
void main() {
  test('a recipient is its id, name and picture', () {
    expect(
      const GiftRecipient(id: '1', name: 'A', avatar: 'u'),
      const GiftRecipient(id: '1', name: 'A', avatar: 'u'),
    );
    expect(const GiftRecipient(id: '1', name: 'A'), isNot(const GiftRecipient(id: '2', name: 'A')));
    expect(const GiftRecipient(id: '1', name: 'A'), isNot(const GiftRecipient(id: '1', name: 'B')));
    expect(const GiftRecipient(id: '1', name: 'A', avatar: 'u'), isNot(const GiftRecipient(id: '1', name: 'A')));
    expect(const GiftRecipient(id: '1', name: 'A').avatar, isNull);
  });

  test('the gift contract names no room kit', () {
    for (final path in [
      'lib/src/features/gift/domain/gift_transport.dart',
    ]) {
      final src = File(path).readAsStringSync();
      expect(src, isNot(contains('utd_audio_room_kit')), reason: path);
      expect(src, isNot(contains('utd_live_room_kit')), reason: path);
      expect(src, isNot(contains('UTDParticipant')), reason: path);
    }
  });

  test('the live stage offers the host first, by id, with no picture it has not got', () {
    LiveRoomData.instance.reset();

    final out = const LiveGiftTransport(placeId: '88', ownerId: '7').currentRecipients();

    expect(out, [{'id': '7', 'name': '', 'avatar': null}]);
    expect(const LiveGiftTransport(placeId: '88', ownerId: '').currentRecipients(), isEmpty);
    expect(const LiveGiftTransport(placeId: '88', ownerId: '0').currentRecipients(), isEmpty);
  });
}
