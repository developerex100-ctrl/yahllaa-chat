import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/component/messages/messages_view.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

/// App wave5e #328/#329: the room's chat row asks the registered chat lines for
/// the feature messages (lucky-gift win, lucky box sent / won) instead of
/// importing the gift and lucky-box views.
// The wire names of the two lucky-box chat lines. The lucky box is a feature of its own now and the room names none of its types: the lines
// reach the room only through `roomChatLines`, so the test spells the keys itself.
const _sendBoxKey = 'sendBoxMessageKey';
const _winBoxKey = 'winInLuckyBoxMessageKey';

void main() {
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_room_feature_lines_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(roomChatLines.clear);
  tearDown(roomChatLines.clear);

  UTDChatMessage msg(String text, Map<String, dynamic> data) => UTDChatMessage(
        senderUserId: '5',
        senderName: 'Sara',
        text: text,
        timestamp: DateTime(2026),
        messageID: 'm1',
        userData: data,
      );

  Widget host(Widget child) => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
      );

  RoomChatLine fake(String id, List<RoomMessage> seen) => RoomChatLine(
        id: id,
        builder: (context, message, fontSize) {
          seen.add(message);
          return Text('LINE:$id');
        },
      );

  testWidgets('a lucky-gift win is drawn by the registered line, with the message data', (t) async {
    final seen = <RoomMessage>[];
    roomChatLines.register(fake('lucky_gift_winner', seen));
    await t.pumpWidget(host(MessagesView(message: msg('lucky_gift_winner', {'coins': '9', 'gift': 'x'}))));

    expect(find.text('LINE:lucky_gift_winner'), findsOneWidget);
    expect(seen.single.data['gift'], 'x');
    expect(seen.single.data['senderName'], 'Sara');
  });

  testWidgets('a lucky box sent or won is drawn by the registered lines; a win carries its coins', (t) async {
    final sent = <RoomMessage>[];
    final won = <RoomMessage>[];
    roomChatLines
      ..register(fake(_sendBoxKey, sent))
      ..register(fake(_winBoxKey, won));

    await t.pumpWidget(host(MessagesView(message: msg(_sendBoxKey, {'boxId': 3}))));
    expect(find.text('LINE:${_sendBoxKey}'), findsOneWidget);
    expect(sent.single.data['boxId'].toString(), '3');

    await t.pumpWidget(host(MessagesView(message: msg(_winBoxKey, {'coins': 40}))));
    expect(find.text('LINE:${_winBoxKey}'), findsOneWidget);
    expect(won.single.data['coins'].toString(), '40');
    expect(won.single.data['senderName'], 'Sara');
  });

  testWidgets('without those features the same messages are ordinary comments and nothing throws', (t) async {
    await t.pumpWidget(host(MessagesView(message: msg('lucky_gift_winner', {}))));
    expect(find.text('lucky_gift_winner'), findsWidgets);
    expect(t.takeException(), isNull);

    await t.pumpWidget(host(MessagesView(message: msg('just a comment', {}))));
    expect(find.text('just a comment'), findsWidgets);
  });

  UTDChatMessage proven(String? identity, Map<String, dynamic> data) => UTDChatMessage(
        senderUserId: '5',
        senderIdentity: identity,
        senderName: 'Sara',
        text: 'lucky_gift_winner',
        timestamp: DateTime(2026),
        messageID: 'm2',
        userData: data,
      );

  testWidgets('a chat line is handed the identity the transport proved for its publisher (provenSenderId)', (t) async {
    final seen = <RoomMessage>[];
    roomChatLines.register(fake('lucky_gift_winner', seen));

    await t.pumpWidget(host(MessagesView(message: proven('7', {'winId': 'lr_1', 'senderId': '7'}))));

    expect(seen.single.data['provenSenderId'], '7');
  });

  testWidgets('a line cannot name another person as its proven sender: the attributes come first, the proven identity wins', (t) async {
    final seen = <RoomMessage>[];
    roomChatLines.register(fake('lucky_gift_winner', seen));

    await t.pumpWidget(host(MessagesView(message: proven('9', {'winId': 'lr_1', 'senderId': '7', 'provenSenderId': '7'}))));

    expect(seen.single.data['provenSenderId'], '9', reason: 'the member who published it is 9, whatever the attributes say');
    expect(seen.single.data['senderId'], '7', reason: 'the claimed id stays for the line to compare against');
  });

  testWidgets('a line with no proven identity (one the kit did not receive from a participant) gets an empty one', (t) async {
    final seen = <RoomMessage>[];
    roomChatLines.register(fake('lucky_gift_winner', seen));

    await t.pumpWidget(host(MessagesView(message: proven(null, {'winId': 'lr_1', 'senderId': '7', 'provenSenderId': '7'}))));

    expect(seen.single.data['provenSenderId'], '');
  });

  test('the audio chat row no longer imports the gift or lucky-box views', () {
    final s = File('lib/src/features/room/presentation/component/messages/messages_view.dart').readAsStringSync();
    expect(s.contains('features/gift/'), isFalse);
    expect(s.contains('lucky_box_view'), isFalse);
    expect(s.contains('lucky_box_winner_view'), isFalse);
    expect(s.contains('_featureLine(context, fontSize)'), isTrue);
  });
}
