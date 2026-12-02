// The photo with words under it is one message in the kit shell: the words are the sender's, the photo opens the viewer.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/chats/common/message_state.dart';
import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'package:general/src/features/messages/domain/entities/messages_entity.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

final List<int> _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');

const _params = MessagesParameter(name: 'Peer', image: '', userId: '7', hasColorName: false);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUpAll(() => initializeDateFormatting('en'));
  setUp(() => dir = Directory.systemTemp.createTempSync('caption_widget_'));
  tearDown(() => dir.deleteSync(recursive: true));

  MessagesEntity entity({String? caption}) => MessagesEntity(
        id: 1,
        clientKey: 'k1',
        userId: 7,
        type: 'img',
        message: caption,
        createdAt: DateTime.now().toUtc().toIso8601String(),
        messageState: MessageState.sent,
        albums: AlbumsEntity(isLocal: true, file: (File('${dir.path}/p.png')..writeAsBytesSync(_png)).path),
      );

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
    ));
    await tester.pump();
  }

  testWidgets('the caption under the photo is the words the sender wrote, inside the kit message shell', (tester) async {
    await pump(tester, MessageImageAndTextWidget(entity: entity(caption: 'hello caption'), params: _params));
    expect(find.text('hello caption', findRichText: true), findsOneWidget);
    expect(find.byType(AppMessageShell), findsOneWidget);
    expect(tester.widget<AppMessageShell>(find.byType(AppMessageShell)).padded, isTrue);
  });

  testWidgets('a photo with no words is the picture alone, edge to edge in the same shell', (tester) async {
    await pump(tester, MessageMediaBody(entity: entity()));
    expect(tester.widget<AppMessageShell>(find.byType(AppMessageShell)).padded, isFalse);
    expect(find.byType(AppLinkedText), findsNothing);
  });

  testWidgets('the photo with a caption is a tap target for the viewer', (tester) async {
    await pump(tester, MessageImageAndTextWidget(entity: entity(caption: 'hi'), params: _params));
    expect(find.byKey(const ValueKey('caption_image_tap')), findsOneWidget);
  });
}
