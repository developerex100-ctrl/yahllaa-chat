import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/features/room/room_user_row.dart';
import 'package:general/src/components/utd_stream/special_message.dart';

class _Banner implements SpecialMessage {
  final on = ValueNotifier<bool>(false);
  final sent = <String>[];
  @override
  ValueListenable<bool> get isEnabled => on;
  @override
  void enable() => on.value = true;
  @override
  void disable() => on.value = false;
  @override
  Future<String> fetchPrice() async => '50';
  @override
  void send({required String roomId, required String message}) =>
      sent.add('$roomId:$message');
  @override
  void received(Map<String, dynamic> payload) {}
  @override
  Widget get rejectionListener => const SizedBox.shrink();
}

/// app#360 card 4e: the two things the room message box needed from the audio
/// room - the special message and the row of a person - are ports in core, so the
/// box can leave the room feature.
void main() {
  tearDown(() {
    SpecialMessages.clear();
    RoomUserRows.clear();
  });

  group('SpecialMessages', () {
    test('without a feature: not available, off, empty price, sending is nothing',
        () async {
      expect(SpecialMessages.available, isFalse);
      expect(SpecialMessages.current.isEnabled.value, isFalse);
      SpecialMessages.current.enable();
      expect(SpecialMessages.current.isEnabled.value, isFalse,
          reason: 'the null special message never turns on');
      expect(await SpecialMessages.current.fetchPrice(), '');
      expect(() => SpecialMessages.current.send(roomId: '1', message: 'x'),
          returnsNormally);
    });

    test('a provided special message is the one asked, and registering again replaces it',
        () async {
      final first = _Banner();
      final second = _Banner();
      SpecialMessages.provide(first);
      expect(SpecialMessages.available, isTrue);
      SpecialMessages.provide(second);
      SpecialMessages.current.enable();
      SpecialMessages.current.send(roomId: '9', message: 'hi');

      expect(second.on.value, isTrue);
      expect(first.on.value, isFalse);
      expect(second.sent, ['9:hi']);
      expect(await SpecialMessages.current.fetchPrice(), '50');
    });

    test('clear goes back to the null special message', () {
      SpecialMessages.provide(_Banner());
      SpecialMessages.clear();
      expect(SpecialMessages.available, isFalse);
    });
  });

  group('RoomUserRows', () {
    testWidgets('no builder: the row is nothing', (t) async {
      late Widget row;
      await t.pumpWidget(Builder(builder: (c) {
        row = RoomUserRows.build(
            c, const RoomSceneContext(roomId: '1', ownerId: '2', isHost: false));
        return row;
      }));
      expect(RoomUserRows.available, isFalse);
      expect(row, isA<SizedBox>());
    });

    testWidgets('the builder gets the scene with the user in the extras',
        (t) async {
      RoomSceneContext? seen;
      RoomUserRows.provide((c, s) {
        seen = s;
        return const Text('row', textDirection: TextDirection.ltr);
      });
      await t.pumpWidget(Builder(
        builder: (c) => RoomUserRows.build(
          c,
          const RoomSceneContext(
            roomId: '1',
            ownerId: '2',
            isHost: false,
            extras: {roomUserRowUserExtra: 'someone'},
          ),
        ),
      ));

      expect(find.text('row'), findsOneWidget);
      expect(seen?.roomId, '1');
      expect(seen?.extras[roomUserRowUserExtra], 'someone');
    });
  });
}
