import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/parameters.dart';
import 'package:general/src/features/room/presentation/component/buttons/basic_tool/chat_button.dart';

class _FakeChat {
  final ValueNotifier<int> unread = ValueNotifier<int>(0);
  final List<bool> inboxFromRoom = [];

  PlaceEntry get entry => PlaceEntry(id: 'chats', data: {
        'openConversation': (BuildContext context, MessagesParameter params) async {},
        'openInbox': (BuildContext context, bool fromRoom) async =>
            inboxFromRoom.add(fromRoom),
        'unreadCount': unread,
      });
}

Widget _app(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: Center(child: child))),
    );

/// The room's chat button and the profile card's "message" button reach the
/// conversations through the `chats.open` place and never import the chat feature.
void main() {
  tearDown(Places.clear);

  testWidgets('the room chat button opens the inbox as the room sheet and shows the opener unread count', (tester) async {
    final chat = _FakeChat();
    Places.register('chats.open', chat.entry);
    await tester.pumpWidget(_app(const ChatButton()));

    expect(find.text('3'), findsNothing);
    chat.unread.value = 3;
    await tester.pump();
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.byType(ChatButton));
    expect(chat.inboxFromRoom, [true]);
  });

  testWidgets('a build without the chat feature draws no chat button', (tester) async {
    await tester.pumpWidget(_app(const ChatButton()));
    expect(find.byType(InkWell), findsNothing);
  });

  test('the room files no longer import the chat feature', () {
    for (final f in [
      'lib/src/features/room/presentation/component/buttons/basic_tool/chat_button.dart',
      'lib/src/features/room/presentation/component/profile/new_profile_body.dart',
    ]) {
      expect(File(f).readAsStringSync().contains('features/chats/'), isFalse, reason: f);
    }
  });

  test('the profile card message button goes through chats.open', () {
    final s = File('lib/src/features/room/presentation/component/profile/new_profile_body.dart').readAsStringSync();
    expect(s.contains("'openConversation'"), isTrue);
    expect(s.contains("Places.entry('chats.open'"), isTrue);
    expect(s.contains('Routes.messages'), isFalse);
  });
}
