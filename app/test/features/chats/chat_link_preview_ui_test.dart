// The card of a link: in the write box (with its X) and in the bubble above the words, light and dark, left to right and right to left.
// With LINK_PREVIEW_SHOTS set it also writes a picture of each screen to that folder.

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/core/ui/ui.dart';
import 'package:general/src/features/chats/common/chat_text.dart';
import 'package:general/src/features/chats/common/link_preview.dart';
import 'package:general/src/features/chats/common/link_preview_draft.dart';
import 'package:general/src/features/chats/presentation/link_preview_widgets.dart';

const _long = LinkPreview(
  url: 'https://news.example.com/world/the-very-long-headline-of-a-story-that-goes-over-two-lines-of-the-card',
  title: 'The very long headline of a story that goes over two lines of the card and then some more words',
  description: 'A description that is long enough to be cut after two lines so the card never grows without an end.',
  domain: 'news.example.com',
);

const _short = LinkPreview(url: 'https://a.example.com/x', title: 'Short', domain: 'a.example.com');

const _arabic = LinkPreview(url: 'https://akhbar.example.com/x', title: 'عنوان الخبر الذي يظهر في البطاقة', description: 'وصف قصير للخبر', domain: 'akhbar.example.com');

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

Widget _picture() => const ColoredBox(color: Color(0xFF8899AA), child: Center(child: Icon(Icons.image, size: 40)));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final out = Platform.environment['LINK_PREVIEW_SHOTS'];
  final shoot = out != null && out.isNotEmpty;

  setUpAll(() async {
    if (!shoot) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'E:/DevTools/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out!).createSync(recursive: true);
  });

  tearDown(() => AppThemeMode.setForTest(null));

  Future<void> pumpHost(WidgetTester tester, Widget body, {required ThemeChoice look, required TextDirection dir, GlobalKey? key}) async {
    AppThemeMode.setForTest(look);
    tester.view.physicalSize = const Size(375, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'AppFont', brightness: look == ThemeChoice.dark ? Brightness.dark : Brightness.light),
          builder: (c, w) => Directionality(textDirection: dir, child: w!),
          home: Scaffold(backgroundColor: AppRole.surface, body: body),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> save(WidgetTester tester, GlobalKey key, String name) async {
    if (!shoot) return;
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 2);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File('$out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
    });
  }

  Widget bubbles(TextDirection dir) {
    final bool rtl = dir == TextDirection.rtl;
    final LinkPreview card = rtl ? _arabic : _long;
    Widget row(Widget w, {required bool mine}) => Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: Align(alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart, child: w),
        );
    return Column(
      children: [
        const SizedBox(height: 12),
        row(
          AppMessageShell(
            mine: false,
            time: '10:28',
            child: ChatText(rtl ? 'شوف الخبر ده ${card.url}' : 'Read this ${card.url}', linkPreview: card),
          ),
          mine: false,
        ),
        row(
          AppMessageShell(
            mine: true,
            time: '10:29',
            status: AppMessageStatus.sent,
            child: ChatText(rtl ? 'تمام ${_short.url}' : 'Thanks ${_short.url}', mine: true, linkPreview: _short),
          ),
          mine: true,
        ),
        row(
          AppMessageShell(
            mine: false,
            time: '10:30',
            child: ChatText('A link with no data: https://nodata.example.com/page'),
          ),
          mine: false,
        ),
      ],
    );
  }

  for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
    for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
      final tag = '${dir == TextDirection.rtl ? 'rtl' : 'ltr'}_${look == ThemeChoice.dark ? 'dark' : 'light'}';

      testWidgets('the bubble draws the card above the words, a message with no card is only words ($tag)', (tester) async {
        final key = GlobalKey();
        await pumpHost(tester, bubbles(dir), look: look, dir: dir, key: key);

        expect(find.byKey(const ValueKey('chat_link_card')), findsNWidgets(2), reason: 'the two messages that have a card');
        expect(find.byKey(const ValueKey('link_card_title')), findsNWidgets(2));
        expect(find.byKey(const ValueKey('link_card_domain')), findsNWidgets(2));
        expect(find.text('A link with no data: https://nodata.example.com/page', findRichText: true), findsOneWidget);
        // the card is above the words of the same message
        final card = tester.getTopLeft(find.byKey(const ValueKey('chat_link_card')).first);
        final words = tester.getTopLeft(find.byType(AppExpandableText).first);
        expect(card.dy, lessThan(words.dy));
        expect(tester.takeException(), isNull);
        await save(tester, key, 'bubbles_$tag');
      });

      testWidgets('the card in the write box has the picture, the title, the domain and an X that cancels it ($tag)', (tester) async {
        final key = GlobalKey();
        final text = TextEditingController();
        addTearDown(text.dispose);
        final draft = LinkPreviewDraft(wait: Duration.zero, fetch: (_) async => dir == TextDirection.rtl ? _arabic : _long)..bind(text);
        addTearDown(draft.dispose);
        await pumpHost(
          tester,
          Column(children: [
            const Spacer(),
            ListenableBuilder(
              listenable: draft,
              builder: (context, _) => AppComposerBar(
                controller: text,
                hint: dir == TextDirection.rtl ? 'اكتب رسالة' : 'Message',
                replyPreview: draft.preview == null ? null : ChatLinkPreviewBar(draft: draft),
                onSend: () {},
                onMic: () {},
                onCamera: () {},
                onAttach: () {},
              ),
            ),
          ]),
          look: look,
          dir: dir,
          key: key,
        );
        expect(find.byKey(const ValueKey('link_preview_bar')), findsNothing, reason: 'nothing before a link is typed');

        text.text = dir == TextDirection.rtl ? 'اقرأ https://akhbar.example.com/x' : 'Read https://news.example.com/world/story';
        await tester.pump(const Duration(milliseconds: 1));
        await tester.pump();
        await tester.pump();

        expect(find.byKey(const ValueKey('link_preview_bar')), findsOneWidget);
        expect(find.byKey(const ValueKey('link_preview_bar_title')), findsOneWidget);
        expect(find.byKey(const ValueKey('link_preview_bar_domain')), findsOneWidget);
        await save(tester, key, 'composer_$tag');

        await tester.tap(find.byKey(const ValueKey('link_preview_close')));
        await tester.pump();

        expect(find.byKey(const ValueKey('link_preview_bar')), findsNothing, reason: 'the X cancels the card');
        expect(draft.take().declined, isTrue);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('the card with a picture, with a very long title and with a short one (kit widget, light)', (tester) async {
    final key = GlobalKey();
    await pumpHost(
      tester,
      Column(children: [
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.all(12),
          child: AppMessageShell(
            mine: false,
            time: '10:28',
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AppLinkCard(title: _long.title, description: _long.description, domain: _long.domain, image: _picture(), semanticLabel: 'Open the link'),
              const SizedBox(height: 8),
              const Text('Read this'),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: AppMessageShell(
            mine: true,
            time: '10:29',
            status: AppMessageStatus.read,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AppLinkCard(title: _short.title, domain: _short.domain, image: _picture(), mine: true),
              const SizedBox(height: 8),
              const Text('Thanks'),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: AppLinkPreviewBar(title: _long.title, domain: _long.domain, image: _picture(), closeLabel: 'Remove', onClose: () {}),
        ),
      ]),
      look: ThemeChoice.light,
      dir: TextDirection.ltr,
      key: key,
    );

    expect(find.byKey(const ValueKey('link_card_image')), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    final titleHeight = tester.getSize(find.byKey(const ValueKey('link_card_title')).first).height;
    final shortHeight = tester.getSize(find.byKey(const ValueKey('link_card_title')).last).height;
    expect(titleHeight, greaterThan(shortHeight), reason: 'the long title takes two lines');
    expect(titleHeight, lessThan(shortHeight * 3), reason: 'and is cut there');
    await save(tester, key, 'kit_with_picture_light');
  });

  testWidgets('a tap on the card is the caller\'s, and the card names itself to a screen reader', (tester) async {
    var taps = 0;
    await pumpHost(
      tester,
      Center(child: AppLinkCard(title: 'T', domain: 'a.example.com', onTap: () => taps++, semanticLabel: 'Open the link')),
      look: ThemeChoice.light,
      dir: TextDirection.ltr,
    );

    await tester.tap(find.byKey(const ValueKey('link_card')));
    expect(taps, 1);
    final named = tester.widgetList<Semantics>(find.descendant(of: find.byType(AppLinkCard), matching: find.byType(Semantics))).where((w) => w.properties.label == 'Open the link' && w.properties.button == true);
    expect(named, hasLength(1));
  });

  testWidgets('the close button is named for a screen reader and has a tooltip', (tester) async {
    var closed = 0;
    await pumpHost(
      tester,
      Align(alignment: Alignment.bottomCenter, child: AppLinkPreviewBar(title: 'T', domain: 'a.example.com', closeLabel: 'Remove the link preview', onClose: () => closed++)),
      look: ThemeChoice.light,
      dir: TextDirection.ltr,
    );

    expect(find.byTooltip('Remove the link preview'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('link_preview_close')));
    expect(closed, 1);
  });

  testWidgets('a card in dark reads: the ink of the title and the domain clears 4.5:1 over the card fill', (tester) async {
    await pumpHost(tester, Center(child: AppLinkCard(title: 'T', domain: 'a.example.com')), look: ThemeChoice.dark, dir: TextDirection.ltr);

    final title = tester.widget<Text>(find.byKey(const ValueKey('link_card_title'))).style!.color!;
    final domain = tester.widget<Text>(find.byKey(const ValueKey('link_card_domain'))).style!.color!;
    final material = tester.widget<Material>(find.descendant(of: find.byType(AppLinkCard), matching: find.byType(Material)).first);
    final fill = Color.alphaBlend(material.color!, AppRole.surface);

    double ratio(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
    }

    expect(ratio(title, fill), greaterThan(4.5));
    expect(ratio(domain, fill), greaterThan(4.5));
  });
}
