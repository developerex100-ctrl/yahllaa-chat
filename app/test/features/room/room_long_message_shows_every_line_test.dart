// A long room message must show every line; the bubble grows with
// the text (owner decision: dynamic bubble). Pumps the real MessagesView.
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/component/messages/messages_view.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

const _long = 'Peace be upon you. Peace be upon you. Peace be upon you. '
    'Peace be upon you. Peace be upon you.';

UTDChatMessage _msg(String text, {String bubble = ''}) => UTDChatMessage(
      senderUserId: '9',
      senderIdentity: '9',
      senderName: 'Nour',
      text: text,
      timestamp: DateTime(2026, 10, 7),
      messageID: 'm-long',
      userData: {
        'type': 'message',
        'img': '',
        'c': '',
        'buId': '-1',
        'bu': bubble,
      },
    );

Future<void> _pump(WidgetTester tester, UTDChatMessage m) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: MessagesView(message: m))),
      ),
    ),
  );
  await tester.pump();
}

RenderParagraph _paragraphOf(WidgetTester tester) {
  final finder = find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText().contains('Peace be upon'));
  expect(finder, findsOneWidget);
  return tester.renderObject<RenderParagraph>(finder);
}

void main() {
  setUpAll(() {
    Hive.init(Directory.systemTemp.createTempSync('long_message').path);
  });

  for (final bubble in ['', 'https://example.invalid/bubble.png']) {
    testWidgets('long message, bubble="${bubble.isEmpty ? 'none' : 'art'}": '
        'every line is laid out and none is cut', (tester) async {
      await _pump(tester, _msg(_long, bubble: bubble));
      final p = _paragraphOf(tester);
      final text = p.text.toPlainText();
      final boxes = p.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: text.length));
      final tops = {for (final b in boxes) b.top.round()};
      expect(tops.length, greaterThanOrEqualTo(3),
          reason: 'wraps onto several lines, none dropped');
      expect(p.didExceedMaxLines, isFalse);
      expect(boxes.map((b) => b.bottom).reduce((a, b) => a > b ? a : b),
          lessThanOrEqualTo(p.size.height + 0.5),
          reason: 'the last line is inside the paragraph box');
      expect(tester.takeException(), isNull);
    });
  }
}
