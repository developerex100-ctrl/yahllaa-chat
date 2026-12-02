import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/channels/presentation/channel_chat/view/widgets/channel_reply_box.dart';
import 'package:general/src/features/chat_stories/presentation/story_look.dart';
import 'package:general/src/features/chats/chats_assets.dart';
import 'package:general/src/features/chats/data/local/app_database.dart' show Message;
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/customer_service/support/widgets/support_rating_sheet.dart';
import 'package:general/src/features/groups/presentation/group_chat/view/widgets/group_reply_box.dart';

/// Not a regression test: a SCREENSHOT TOOL for the chat screens that used to paint a status colour as decoration. Does nothing unless
/// NO_DECOR_SHOTS_DIR (where the PNGs go) and NO_DECOR_ROLES (a `{light:{roles}, dark:{roles}}` file of one identity) are set; NO_DECOR_IDENTITY names the identity in the file names (red when unset).
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

Message _message(String body) => Message(
      localId: 1,
      clientKey: 'k1',
      serverMessageId: 5,
      roomId: 1,
      serverSeq: 3,
      senderId: 9,
      kind: MessageKind.user,
      type: MessageContentType.text,
      body: body,
      createdAtClient: DateTime.now().millisecondsSinceEpoch,
      state: MessageState.sent,
      deleteState: MessageDeleteState.none,
      forwarded: false,
    );

typedef _Scene = ({Widget Function() build, Future<void> Function(WidgetTester tester)? act});

void main() {
  final out = Platform.environment['NO_DECOR_SHOTS_DIR'];
  final rolesFile = Platform.environment['NO_DECOR_ROLES'];
  final identity = Platform.environment['NO_DECOR_IDENTITY'] ?? 'red';
  final enabled = out != null && out.isNotEmpty && rolesFile != null && rolesFile.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
  });

  final scenes = <String, _Scene>{
    'reply_boxes': (
      build: () => Scaffold(
            appBar: const AppConversationHeader(title: 'Reply', subtitle: 'channel and group'),
            body: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              ChannelReplyBox(replyTo: _message('See you at nine in the main hall'), onClear: () {}),
              const SizedBox(height: 16),
              GroupReplyBox(replyTo: _message('Bring the photos with you'), onClear: () {}),
            ]),
          ),
      act: null,
    ),
    'rating_sheet': (
      build: () => Builder(
            builder: (context) => Scaffold(
              appBar: const AppConversationHeader(title: 'Support', subtitle: 'closed'),
              body: Center(child: AppButton(label: 'Rate', onPressed: () => showSupportRatingSheet(context, (_, __) async {}))),
            ),
          ),
      act: (tester) async {
        await tester.tap(find.text('Rate'));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(seconds: 2));
        await tester.tap(find.byKey(const ValueKey('rate_star_4')), warnIfMissed: false);
        await tester.pump(const Duration(seconds: 1));
      },
    ),
    'story_fills': (
      build: () => Scaffold(
            appBar: const AppConversationHeader(title: 'Text status', subtitle: 'pick a colour'),
            body: GridView.count(
              crossAxisCount: 4,
              padding: const EdgeInsets.all(12),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                for (final name in ['primary', 'secondary', 'accent', 'success', 'info', 'warning', 'danger', 'neutral'])
                  Container(
                    decoration: BoxDecoration(color: storyBackground(name == 'primary' ? null : name), borderRadius: BorderRadius.circular(12)),
                    alignment: Alignment.center,
                    child: Text(name, style: TextStyle(color: storyInk(name == 'primary' ? null : name), fontSize: 12)),
                  ),
              ],
            ),
          ),
      act: null,
    ),
  };

  for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
    for (final s in scenes.entries) {
      final name = '${identity}_${look == ThemeChoice.dark ? 'dark' : 'light'}_${s.key}';
      testWidgets(name, (tester) async {
        if (!enabled) return;
        final roles = jsonDecode(File(rolesFile).readAsStringSync()) as Map<String, dynamic>;
        PanelColors.install({'version': identity, 'light': roles['light'], 'dark': roles['dark']});
        AppThemeMode.setForTest(look);
        addTearDown(() => AppThemeMode.setForTest(null));
        debugDisableShadows = false;
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final key = GlobalKey();
        await tester.pumpWidget(RepaintBoundary(
          key: key,
          child: ScreenUtilInit(
            designSize: const Size(400, 900),
            builder: (_, __) => MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: LightTheme.theme,
              home: s.value.build(),
            ),
          ),
        ));
        await tester.pump(const Duration(milliseconds: 300));
        final act = s.value.act;
        if (act != null) await act(tester);
        await tester.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await boundary.toImage(pixelRatio: 2.75);
          final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
          File('$out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
        });
        debugDisableShadows = true;
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }
}
