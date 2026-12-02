// A photo that carries words under it must open full screen when tapped, like a photo without words.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/chats/data/engine/chat_media_store.dart';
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
    dir = Directory.systemTemp.createTempSync('caption_image_');
    Hive.init('${dir.path}/hive');
    await di.reset();
  });

  tearDown(() async {
    await di.reset();
    dir.deleteSync(recursive: true);
  });

  MessagesEntity photo({required bool local}) => MessagesEntity(
        id: 1,
        clientKey: 'k1',
        userId: MyDataModel.getInstance().id,
        type: 'img',
        message: 'hello',
        createdAt: DateTime.now().toUtc().toIso8601String(),
        messageState: MessageState.sent,
        albums: AlbumsEntity(
          isLocal: local,
          file: local ? (File('${dir.path}/p.png')..writeAsBytesSync(_png)).path : 'chat/p.png',
        ),
      );

  Future<void> pump(WidgetTester tester, MessagesEntity entity) => tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Scaffold(body: MessageImageAndTextWidget(entity: entity, params: _params)),
        ),
      ));

  for (final local in [true, false]) {
    testWidgets('${local ? 'a photo still on the phone' : 'an uploaded photo'} with a caption opens the viewer on tap', (tester) async {
      if (!local) {
        // The uploaded photo is on the phone (this phone sent it): it opens from there.
        final kept = File('${dir.path}/kept.png')..writeAsBytesSync(_png);
        ChatMediaStore.instance = ChatMediaStore(folder: () async => Directory('${dir.path}/m'), sent: (_) => kept);
        await tester.runAsync(ChatMediaStore.instance.ensureReady);
      }
      await pump(tester, photo(local: local));
      await tester.pump();
      await tester.pump();
      expect(find.byType(InteractiveViewer), findsNothing);

      await tester.tap(find.byKey(const ValueKey('caption_image_tap')));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(InteractiveViewer), findsOneWidget, reason: 'the full-screen viewer is on screen');
    });
  }

  testWidgets('a received photo that is not on the phone yet does not open: the tap starts its download', (tester) async {
    final started = <String>[];
    ChatMediaStore.instance = _Asked(started, folder: () async => Directory('${dir.path}/m2'));
    await tester.runAsync(ChatMediaStore.instance.ensureReady);
    await pump(tester, photo(local: false));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('caption_image_tap')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(InteractiveViewer), findsNothing);
    expect(started, ['chat/p.png']);
  });
}

class _Asked extends ChatMediaStore {
  _Asked(this.started, {required super.folder}) : super(sent: (_) => null);
  final List<String> started;

  @override
  Future<void> start(String url) async => started.add(url);
}
