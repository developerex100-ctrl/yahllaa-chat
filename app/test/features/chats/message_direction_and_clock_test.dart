import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:general/src/core/utils/methods.dart';
import 'package:general/src/core/widgets/initials_avatar.dart';
import 'package:general/src/features/chats/common/message_clock.dart';
import 'package:general/src/features/chats/common/message_direction.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/message_icon_type.dart';

const _arabicWithLatinEmojiAndBrackets = 'عندي في img نوعها 📷 وصلتني الصورة (السيرفر) تمام.';

Widget _host(Widget child, {TextDirection screen = TextDirection.ltr}) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Directionality(textDirection: screen, child: Scaffold(body: child)),
      ),
    );

TextDirection _directionAround(WidgetTester tester, Finder text) =>
    Directionality.of(tester.element(text));

void main() {
  group('the direction of a message is the direction of its first strong letter', () {
    test('Arabic with a Latin word, an emoji and brackets is right to left', () {
      expect(MessageDirection.of(_arabicWithLatinEmojiAndBrackets), TextDirection.rtl);
      expect(MessageDirection.of('(مرحبا) hello'), TextDirection.rtl);
      expect(MessageDirection.of('📷 123 مرحبا'), TextDirection.rtl);
    });

    test('Latin with an Arabic word is left to right', () {
      expect(MessageDirection.of('see you at الساعة 5'), TextDirection.ltr);
      expect(MessageDirection.of('((hello))'), TextDirection.ltr);
    });

    test('digits, emoji and signs alone have none (the screen decides)', () {
      expect(MessageDirection.of('📷 123 (…)'), isNull);
      expect(MessageDirection.of(''), isNull);
    });
  });

  testWidgets('the preview of the last message in the list lays an Arabic text out right to left on a left-to-right screen', (tester) async {
    await tester.pumpWidget(_host(const MessageIconType(type: 'text', message: _arabicWithLatinEmojiAndBrackets)));

    expect(_directionAround(tester, find.textContaining('عندي')), TextDirection.rtl);
  });

  testWidgets('the preview of an English text stays left to right on a right-to-left screen', (tester) async {
    await tester.pumpWidget(_host(const MessageIconType(type: 'text', message: 'see you at the office'), screen: TextDirection.rtl));

    expect(_directionAround(tester, find.textContaining('see you')), TextDirection.ltr);
  });

  testWidgets('a message with no letter takes the direction of the screen', (tester) async {
    await tester.pumpWidget(_host(const MessageIconType(type: 'text', message: '123 📷'), screen: TextDirection.rtl));

    expect(_directionAround(tester, find.textContaining('123')), TextDirection.rtl);
  });

  group('the time under a message is the hour and the minute only', () {
    setUpAll(() => initializeDateFormatting());
    test('04:41:20 is 4:41 AM', () {
      final shown = Methods.utcToLocal('2026-11-02T04:41:20Z', format: MessageClock.format);

      expect(shown, isNot(contains(':20')));
      expect(RegExp(r'^\d{1,2}:\d{2}\s\S+$').hasMatch(shown), isTrue, reason: shown);
    });
  });

  testWidgets('a person without a picture draws the first letter of the name, Arabic too', (tester) async {
    await tester.pumpWidget(_host(const InitialsAvatar(name: 'دينا', size: 40)));

    expect(find.text('د'), findsOneWidget);
  });
}
