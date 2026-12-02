// Closing the full-screen photo must not bring the keyboard back to the message field.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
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
  setUpAll(() => initializeDateFormatting('en'));

  late Directory dir;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('viewer_focus_');
    Hive.init('${dir.path}/hive');
    await di.reset();
  });

  tearDown(() async {
    await di.reset();
    dir.deleteSync(recursive: true);
  });

  testWidgets('closing the photo viewer leaves the message field unfocused', (tester) async {
    final entity = MessagesEntity(
      id: 1,
      clientKey: 'k1',
      userId: MyDataModel.getInstance().id,
      type: 'img',
      message: 'hello',
      createdAt: DateTime.now().toUtc().toIso8601String(),
      messageState: MessageState.sent,
      albums: AlbumsEntity(isLocal: true, file: (File('${dir.path}/p.png')..writeAsBytesSync(_png)).path),
    );
    final focus = FocusNode();
    addTearDown(focus.dispose);

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Column(children: [
            MessageImageAndTextWidget(entity: entity, params: _params),
            TextField(focusNode: focus),
          ]),
        ),
      ),
    ));
    await tester.pump();

    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isTrue);

    await tester.tap(find.byKey(const ValueKey('caption_image_tap')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(InteractiveViewer), findsOneWidget);

    Navigator.of(tester.element(find.byType(InteractiveViewer))).pop();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(InteractiveViewer), findsNothing);
    expect(focus.hasFocus, isFalse, reason: 'the keyboard must not come back after the photo closes');
  });
}
