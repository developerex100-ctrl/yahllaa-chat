import 'package:general/src/features/room/engine/room_wire_routes.dart';
import 'package:general/src/features/room/presentation/rtm_handler/room_wire_routes_impl.dart';
import 'package:general/src/features/room/presentation/room_channel_impl.dart' show audioSystemLine;
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/room_message_processor.dart';
import 'package:general/src/features/live/live_session_impl.dart';
import 'package:general/src/features/room/room.dart';
import 'package:utd_live_room_kit/utd_live_room_kit.dart' as live;

/// issue #29 — the backend's room system lines
/// (RoomController::banRoom, EnteranceController block) arrive as
/// `{Action: SendBroadcastMessage, UserId: <room owner>, UserName: 'room',
/// MessageContent: '<text>'}` with PLAIN text, not JSON. The processor
/// json-decoded that text, got null, and dropped the line, so nobody in the
/// room ever saw it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const ownerId = 7;

  late RoomMessageProcessor processor;
  late List<String> shown;

  setUp(() {
    shown = <String>[];
    roomWireRouteTable.forEach(roomWireRoutes.register);
    processor = RoomMessageProcessor(
      roomId: '4021',
      userModelId: '42',
      isHost: false,
      tickerProvider: const TestVSync(),
    )
      ..systemLineSink = shown.add
      ..roomOwnerId = () => ownerId;
  });

  tearDown(() => processor.dispose());

  /// Through the real batching path, in the exact envelope
  /// RoomDataTrait::sendToStream_2 publishes. [senderIdentity] null is a
  /// server-API frame; anything else was published by that room member.
  Future<void> deliver(
    Map<String, dynamic> frame, {
    String? senderIdentity,
  }) async {
    processor.onDataMessage(frame, senderIdentity: senderIdentity);
    await Future<void>.delayed(const Duration(milliseconds: 120));
  }

  Map<String, dynamic> banLine({int userId = ownerId, String name = 'room'}) =>
      <String, dynamic>{
        'Action': 'SendBroadcastMessage',
        'MessageContent': 'لقد قام Admin بحظر Ali نهائياً',
        'UserId': userId,
        'UserName': name,
      };

  test('a backend ban line is shown in the room chat', () async {
    await deliver(banLine());

    expect(shown, <String>['لقد قام Admin بحظر Ali نهائياً']);
  });

  test('a room member cannot publish a system line', () async {
    // Every member may publish data; only the server API frame is trusted.
    await deliver(banLine(), senderIdentity: '42');

    expect(shown, isEmpty);
  });

  test('the per-user join broadcast is not shown twice', () async {
    // The entering client already posts a `joinRoom` chat every viewer
    // renders in their own language; the backend copy would duplicate it.
    await deliver(<String, dynamic>{
      'Action': 'SendBroadcastMessage',
      'MessageContent': ' joined the room',
      'UserId': 9,
      'UserName': 'Ali',
    });

    expect(shown, isEmpty);
  });

  test('a joiner literally named "room" is still a join, not a system line',
      () async {
    // Moderation lines carry the room owner's id; a join carries the joiner's.
    await deliver(<String, dynamic>{
      'Action': 'SendBroadcastMessage',
      'MessageContent': ' joined the room',
      'UserId': 9,
      'UserName': 'room',
    });

    expect(shown, isEmpty);
  });

  test('JSON command frames are not treated as system lines', () async {
    await deliver(<String, dynamic>{
      'Action': 'SendCustomCommand',
      'MessageContent': jsonEncode(<String, dynamic>{
        'messageContent': <String, dynamic>{'message': 'unknownThing'},
      }),
      'FromUserId': 7,
    });

    expect(shown, isEmpty);
  });

  group('rendering', () {
    Map<String, dynamic> forgedChat() => <String, dynamic>{
          'message': 'chatMessage',
          'senderUserId': '42',
          'senderName': 'Mallory',
          'text': 'لقد قام Admin بحظر Ali نهائياً',
          'timestamp': 0,
          'messageID': 'sys-1',
          'userData': <String, dynamic>{'type': 'system'},
        };

    test('a member chat claiming type=system renders as a normal line', () {
      // The views pick the gold system style from isSystemLine alone.
      expect(
        RoomMessageProcessor.isSystemLine(UTDChatMessage.fromJson(forgedChat())),
        isFalse,
      );
      expect(
        RoomMessageProcessor.isSystemLine(
          live.UTDChatMessage.fromJson(forgedChat()),
        ),
        isFalse,
      );
    });

    test('a line this client created renders as a system line', () {
      expect(
        RoomMessageProcessor.isSystemLine(
          audioSystemLine('x'),
        ),
        isTrue,
      );
      expect(
        RoomMessageProcessor.isSystemLine(
          buildLiveSystemLine('x'),
        ),
        isTrue,
      );
    });

    test('tapping a system line opens no profile', () {
      // Both chat lists open UserRoomProfile unless senderUserId is '-1'.
      expect(audioSystemLine('x').senderUserId, '-1');
      expect(buildLiveSystemLine('x').senderUserId, '-1');
    });
  });
}
