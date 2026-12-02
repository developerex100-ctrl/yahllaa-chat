import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/ranking_home_slots.dart';
import 'package:general/src/features/ranking/ranking_module.dart';
import 'package:hive/hive.dart';

/// The trophy of the home header is an icon the admin can swap from the panel (`ranking.header.ranking`, a one-colour picture): the upload is drawn in the
/// header's ink over the glyph that ships with the app, a header's own glyph for the action wins over the font trophy, and the two home blocks of the ranking
/// (the cards, the stars) draw no picture, so they declare no key.
const _key = 'ranking.header.ranking';
const _link = 'https://cdn.example.test/app-icons/ranking.svg?v=1';
const _ink = Color(0xFF123456);

Finder get _upload => find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey &&
      (w.key! as ValueKey).value.toString().startsWith('up:'),
);

Widget _header({Map<String, HomeGlyphBuilder> glyphs = const {}}) =>
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder:
          (_, __) => MaterialApp(
            home: Scaffold(
              body: Center(
                child: HomeActionStyle(
                  color: _ink,
                  size: 28,
                  glyphs: glyphs,
                  child: Builder(builder: rankingHomeAction.builder),
                ),
              ),
            ),
          ),
    );

void main() {
  setUpAll(
    () => Hive.init(
      Directory.systemTemp.createTempSync('ranking_header_icon').path,
    ),
  );
  setUp(() {
    RemoteIcons.reset();
    RemoteIcons.keepOnDevice = false;
    AppFeatureIcon.uploadBuilder =
        (url, size, fit, onLoaded) =>
            SizedBox(key: ValueKey('up:$url'), width: 10, height: 10);
  });
  tearDown(() {
    RemoteIcons.reset();
    AppFeatureIcon.uploadBuilder = null;
  });

  test('the trophy declares its key and the two other blocks declare none', () {
    expect(rankingHomeAction.iconKey, _key);
    expect(rankingCardsHomeAction.iconKey, isNull);
    expect(rankingStarsHomeAction.iconKey, isNull);
  });

  testWidgets(
    'without an upload the trophy of the font is drawn in the header ink',
    (t) async {
      await t.pumpWidget(_header());
      expect(_upload, findsNothing);
      final icon = t.widget<Icon>(find.byIcon(Icons.emoji_events));
      expect(icon.color, _ink);
      expect(icon.size, 28);
    },
  );

  testWidgets(
    'an upload for the key is drawn, painted in the header ink, and the glyph stays under it',
    (t) async {
      RemoteIcons.apply({
        'app_icons': {_key: _link},
      });
      await t.pumpWidget(_header());
      expect(_upload, findsOneWidget);
      expect(
        find.byIcon(Icons.emoji_events),
        findsOneWidget,
        reason:
            'the glyph keeps its place until the upload is on screen: no blink',
      );
      final paint = t.widget<ColorFiltered>(
        find.ancestor(of: _upload, matching: find.byType(ColorFiltered)).first,
      );
      expect(
        paint.colorFilter,
        const ColorFilter.mode(_ink, BlendMode.srcIn),
        reason: 'a mono icon is painted in the colour of the header',
      );
    },
  );

  testWidgets('an upload for another key is not the trophy', (t) async {
    RemoteIcons.apply({
      'app_icons': {'games.header.games': _link},
    });
    await t.pumpWidget(_header());
    expect(_upload, findsNothing);
  });

  testWidgets(
    'a header with its own glyph for the action draws it instead of the font trophy',
    (t) async {
      await t.pumpWidget(
        _header(
          glyphs: {
            'ranking':
                (c, s) =>
                    SizedBox(key: const ValueKey('own'), width: s, height: s),
          },
        ),
      );
      expect(find.byKey(const ValueKey('own')), findsOneWidget);
      expect(find.byIcon(Icons.emoji_events), findsNothing);
    },
  );
}
