import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/component/messages/messages_view.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

UTDChatMessage _msg({
  required String userId,
  String? identity,
  required String name,
}) =>
    UTDChatMessage(
      senderUserId: userId,
      senderIdentity: identity,
      senderName: name,
      text: 'hello room',
      timestamp: DateTime(2026, 10, 5),
      messageID: 'm-$userId-$name',
      userData: const {'type': 'message', 'img': '', 'c': '', 'buId': '-1'},
    );

Future<void> _pump(WidgetTester tester, UTDChatMessage m) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Scaffold(body: MessagesView(message: m)),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() {
    // The avatar's image cache opens a Hive box; give it a scratch directory.
    Hive.init(Directory.systemTemp.createTempSync('sender_display').path);
  });

  testWidgets('an honest sender shows the name he wrote', (tester) async {
    await _pump(tester, _msg(userId: '9', identity: '9', name: 'Nour'));
    expect(find.textContaining('Nour'), findsWidgets);
  });

  testWidgets('a message the app added itself (no identity) is unchanged',
      (tester) async {
    await _pump(tester, _msg(userId: '9', name: 'Me'));
    expect(find.textContaining('Me'), findsWidgets);
  });

  testWidgets(
      'a forged senderUserId never shows the name the forger wrote: the row '
      'follows the transport identity', (tester) async {
    // The sender wrote the owner's id and the owner's name; the room proved
    // him to be user 777.
    await _pump(
      tester,
      _msg(userId: '1', identity: '777', name: 'Owner (forged)'),
    );
    expect(find.textContaining('Owner (forged)'), findsNothing);
    expect(find.textContaining('#777'), findsWidgets);
  });
}
