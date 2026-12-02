import '../../support/translation_files.dart';
import 'dart:convert';

// ignore: implementation_imports
import 'package:easy_localization/src/localization.dart';
// ignore: implementation_imports
import 'package:easy_localization/src/translations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/partial_ban/partial_ban.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/engine/message_input.dart';

void _load(String code) {
  final map = code == 'en'
      ? <String, dynamic>{}
      : translationsOf('$code')
          as Map<String, dynamic>;
  Localization.load(Locale(code), translations: Translations(map));
}

Future<void> _pump(
  WidgetTester tester,
  ValueNotifier<bool> chatBanned, {
  void Function(String, Map<String, dynamic>)? onSend,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: InRoomMessageInput(
            chatBanned: chatBanned,
            autofocus: false,
            roomIdResolver: () => '1',
            messageSender: onSend ?? (_, __) {},
            participantIds: () => Stream.value(const <int>[]),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

bool _fieldEnabled(WidgetTester tester) {
  final field = tester.widget<TextField>(find.byType(TextField));
  return (field.enabled ?? true) && !field.readOnly;
}

void main() {
  const notice = ValueKey('chat_banned_notice');

  setUp(() {
    _load('en');
    BanService.clear();
    BanService.partialBan = PartialBan.handler;
  });
  tearDown(BanService.clear);

  group('kit chatBanned (the room lists me)', () {
    testWidgets('open by default: input enabled, no notice', (tester) async {
      await _pump(tester, ValueNotifier(false));
      expect(_fieldEnabled(tester), isTrue);
      expect(find.byKey(notice), findsNothing);
    });

    testWidgets('turning true locks the input at once and says why',
        (tester) async {
      final banned = ValueNotifier(false);
      await _pump(tester, banned);

      banned.value = true;
      await tester.pump();

      expect(_fieldEnabled(tester), isFalse);
      expect(find.byKey(notice), findsOneWidget);
      expect(find.text("You're banned from writing"), findsWidgets);
    });

    testWidgets('lifting reopens the input', (tester) async {
      final banned = ValueNotifier(true);
      await _pump(tester, banned);
      expect(_fieldEnabled(tester), isFalse);

      banned.value = false;
      await tester.pump();

      expect(_fieldEnabled(tester), isTrue);
      expect(find.byKey(notice), findsNothing);
    });

    testWidgets('a banned user cannot send even with text typed first',
        (tester) async {
      final sent = <String>[];
      final banned = ValueNotifier(false);
      await _pump(tester, banned, onSend: (m, _) => sent.add(m));

      await tester.enterText(find.byType(TextField), 'hello');
      banned.value = true;
      await tester.pump();
      await tester.tap(find.byIcon(Icons.send));
      await tester.pump();

      expect(sent, isEmpty);
    });

    testWidgets('the message is translated (the server ships the Arabic)',
        (tester) async {
      _load('ar');
      await _pump(tester, ValueNotifier(true));
      expect(find.text(translationsOf('ar')["You're banned from writing"] as String), findsWidgets);
    });
  });

  group('server write restriction (PartialBan.writeLocked)', () {
    testWidgets('locks and reopens with the restriction', (tester) async {
      PartialBan.presentRestriction = (_) {};
      await _pump(tester, ValueNotifier(false));
      expect(_fieldEnabled(tester), isTrue);

      await BanService.onEvent({
        'type': 'restriction_applied',
        'ban': {
          'scope': 'restriction',
          'restriction': 'write',
          'permanent': true,
        },
      });
      await tester.pump();
      expect(_fieldEnabled(tester), isFalse);
      expect(find.byKey(notice), findsOneWidget);

      await BanService.onEvent({
        'type': 'ban_lifted',
        'scope': 'restriction',
        'restriction': 'write',
      });
      await tester.pump();
      expect(_fieldEnabled(tester), isTrue);
    });
  });
}
