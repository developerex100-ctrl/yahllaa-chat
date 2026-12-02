// One header in the app (owner 2026-11-29): a page of the bottom bar wears the big header that melts into the page (HeaderMode.main); the default is the small clean one.
// The classic "me" page (ProfilePage) and the header-art one (HeaderArtMePage) were missed once already: if either loses its mark it falls back to the small header, and this fails.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/me_looks/header_art/header_art_page.dart';
import 'package:general/src/features/profile/presentation/profile/view/profile_screen.dart';
import 'package:general/src/features/themes/themes_palettes.dart';

import 'profile_walk_harness.dart';

void main() {
  setUp(() {
    walkSetUp();
    lookRegistry.clear();
    registerThemePalettes();
    Look.reset();
    Look.apply({themesPalettePoint: 'mico'});
  });
  tearDown(() async {
    Look.reset();
    lookRegistry.clear();
    await walkTearDown();
  });

  for (final entry in <String, Widget>{'ProfilePage': const ProfilePage(), 'HeaderArtMePage': const HeaderArtMePage()}.entries) {
    testWidgets('${entry.key} is a main page: it asks for the main header and wears the big one with the fade', (tester) async {
      await pumpWalk(tester, entry.value, me: myFull);
      final shell = find.descendant(of: find.byType(entry.value.runtimeType), matching: find.byType(BackgroundImgWidget)).first;
      expect(tester.widget<BackgroundImgWidget>(shell).headerMode, HeaderMode.main);
      expect(find.byType(ThemeHeader), findsOneWidget);
      expect(tester.getSize(find.byType(ThemeHeader)).height, greaterThan(kToolbarHeight), reason: 'the big header, not the status bar + toolbar one');
      expect(find.byKey(const ValueKey('theme_header_fade')), findsOneWidget, reason: 'it melts into the page');
    });
  }
}
