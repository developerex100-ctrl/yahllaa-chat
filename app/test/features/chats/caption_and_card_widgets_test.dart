// The words under a photo carry tappable links like any message, and the small card of a person opens, shows, and sends to the chat.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'support/tappable_spans.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:general/src/features/chats/common/chat_text.dart';
import 'package:general/src/features/chats/common/message_state.dart';
import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'package:general/src/features/chats/chat_strings.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/contact_quick_view.dart';
import 'package:general/src/features/messages/domain/entities/messages_entity.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';

final List<int> _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');

const _params = MessagesParameter(name: 'Peer', image: '', userId: '7', hasColorName: false);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUpAll(() => initializeDateFormatting('en'));
  setUp(() => dir = Directory.systemTemp.createTempSync('caption_links_'));
  tearDown(() => dir.deleteSync(recursive: true));

  Widget app(Widget child) => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
      );

  testWidgets('the caption of a photo is drawn by the linked text, and its link is a tappable span', (tester) async {
    final entity = MessagesEntity(
      id: 1,
      clientKey: 'k1',
      userId: 7,
      type: 'img',
      message: 'look https://example.com now',
      createdAt: DateTime.now().toUtc().toIso8601String(),
      messageState: MessageState.sent,
      albums: AlbumsEntity(isLocal: true, file: (File('${dir.path}/p.png')..writeAsBytesSync(_png)).path),
    );

    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(MessageImageAndTextWidget(entity: entity, params: _params)));
    await tester.pump();

    expect(find.byType(AppLinkedText), findsOneWidget);
    expect(tappableTexts(tester, find.byType(AppLinkedText)), ['https://example.com']);
  });

  testWidgets('a link and a phone number in the caption of a photo are tappable, a short number is not', (tester) async {
    final entity = MessagesEntity(
      id: 1,
      clientKey: 'k1',
      userId: 7,
      type: 'img',
      message: 'see https://example.com call +966501234567 room 99887',
      createdAt: DateTime.now().toUtc().toIso8601String(),
      messageState: MessageState.sent,
      albums: AlbumsEntity(isLocal: true, file: (File('${dir.path}/p.png')..writeAsBytesSync(_png)).path),
    );
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(MessageImageAndTextWidget(entity: entity, params: _params)));
    await tester.pump();
    expect(tappableTexts(tester, find.byType(AppLinkedText)), ['https://example.com', '+966501234567']);
  });

  testWidgets('a link and a phone number in a text message, mine or theirs, are tappable, a short number is not', (tester) async {
    for (final mine in [true, false]) {
      await tester.pumpWidget(app(AppMessageShell(mine: mine, child: const ChatText('see https://example.com call +966501234567 room 99887'))));
      expect(tappableTexts(tester, find.byType(AppLinkedText)), ['https://example.com', '+966501234567']);
    }
  });

  testWidgets('a long text folds with a read-more toggle and opens in full', (tester) async {
    await tester.pumpWidget(app(AppMessageShell(mine: false, child: ChatText('word ' * 120))));
    expect(tester.widget<AppLinkedText>(find.byType(AppLinkedText)).maxLines, 9);
    await tester.tap(find.byKey(const ValueKey('expandable_toggle')));
    await tester.pump();
    expect(tester.widget<AppLinkedText>(find.byType(AppLinkedText)).maxLines, isNull);
  });

  testWidgets('a text that fits in its lines does not fold, however many characters it has', (tester) async {
    tester.view.physicalSize = const Size(2400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(AppMessageShell(mine: false, child: ChatText('word ' * 70))));
    expect(find.byKey(const ValueKey('expandable_toggle')).hitTestable(), findsNothing);
  });

  testWidgets('the small card of a person shows the name, and "Message" closes it and goes to the chat', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var messaged = 0;
    await tester.pumpWidget(app(Builder(
      builder: (context) => TextButton(
        onPressed: () => showContactQuickView(context, name: 'Dina', image: '', userId: '7', onMessage: () => messaged++),
        child: const Text('open'),
      ),
    )));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Dina'), findsOneWidget);
    expect(find.text(ChatStrings.viewProfile), findsOneWidget);

    expect(Navigator.of(tester.element(find.text('open'))).canPop(), isTrue, reason: 'the card is a route on top of the page');
    await tester.tap(find.text(ChatStrings.message));
    await tester.pump(const Duration(milliseconds: 600));
    expect(messaged, 1);
    expect(Navigator.of(tester.element(find.text('open'))).canPop(), isFalse, reason: 'the card route is gone');
  });
}
