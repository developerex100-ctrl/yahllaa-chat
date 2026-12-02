import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/chat_room_card.dart';
import 'package:general/src/features/messages/domain/entities/user_chat_entity.dart';

Future<void> _pump(WidgetTester tester, String type) {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(375, 812),
    builder: (_, __) => MaterialApp(
      home: Scaffold(
        body: ChatRoomCard(
          isMe: false,
          onTap: () {},
          onLongPress: () {},
          userChatEntity: UserChatEntity(
            chatId: 1,
            userId: 5,
            unreadMessage: 0,
            name: 'Sara',
            image: '',
            hasColorName: false,
            lastMessage: LastMessageEntity(message: 'see you at nine', type: type, time: '9:41'),
          ),
        ),
      ),
    ),
  ));
}

void main() {
  testWidgets('the last-message preview is 13 and the time is 12', (tester) async {
    await _pump(tester, 'text');
    expect(tester.widget<Text>(find.text('see you at nine')).style!.fontSize, 13);
    expect(tester.widget<Text>(find.text('9:41')).style!.fontSize, 12);
  });

  testWidgets('a photo preview label is 13 too', (tester) async {
    await _pump(tester, 'img');
    final label = tester.widget<Text>(find.text('Photo'));
    expect(label.style!.fontSize, 13);
  });
}
