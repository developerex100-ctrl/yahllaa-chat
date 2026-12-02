// The Me tab's header shows limited data (owner 11-20): the flag and the ID, then the level plates (18 high, whole), then the badges, then the
// status. No age, no VIP mark in the levels row (the VIP shows on the avatar frame), no medals. Arabic and English; a picture at 360.
// Renew the pictures with: flutter test test/features/profile/profile_me_header_rows_test.dart --update-goldens
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/user_fields.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/user_model.dart';
import 'package:general/src/features/profile/presentation/profile/view/profile_screen.dart' as me;
import 'package:hive/hive.dart';

import '../../support/golden_fonts.dart';
import 'profile_walk_harness.dart';

// A plate of the picture's own shape: as wide as its box (aspect x 22), so nothing is padded and the gap between two plates is the row's gap.
Widget _plate(Color a, String label, {double aspect = 2.5, Key? key}) => SizedBox(
      key: key,
      width: 22 * aspect,
      height: 22,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(colors: [a, a.withValues(alpha: 0.6)]), borderRadius: BorderRadius.circular(11)),
        child: Center(child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700))),
      ),
    );

void main() {
  late Directory tmp;
  setUpAll(() async {
    await loadGoldenFonts();
    tmp = await Directory.systemTemp.createTemp('me_header_test');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold the box file for a moment.
    }
  });
  setUp(walkSetUp);
  tearDown(() async {
    identityChips.clear();
    identityMarks.clear();
    identityTags.clear();
    identityStrip.clear();
    await walkTearDown();
  });

  final who = <String, Object?>{
    ...otherFull,
    'gender': 1,
    'country': {'id': 1, 'iso': 'EG', 'e_name': 'Egypt'},
    'profile': {'joined_at': '2026-01-02', 'gender': 1, 'age': 30, 'birthday': '1995-05-05', 'image': ''},
  };
  UserModel mine() => UserModel.fromJson(who);

  void fill() {
    Places.register('user.flag', PlaceEntry(id: 'flag', data: {'builder': (BuildContext c, Map<String, Object?> a) => const SizedBox(key: ValueKey('flag'), width: 18, height: 12, child: ColoredBox(color: Color(0xFFCE1126)))}));
    identityMarks.register(IdentityMarkEntry(id: 'vip', order: 0, builder: (c, s, st) => [IdentityMarkBox(key: const ValueKey('m_vip'), height: st.height, aspect: 1, child: const SizedBox(width: 30, height: 30, child: ColoredBox(color: Color(0xFFB8860B))))]));
    identityMarks.register(IdentityMarkEntry(
      id: 'levels',
      order: 10,
      builder: (c, s, st) => [
        IdentityMarkBox(key: const ValueKey('lv_a'), height: st.height, aspect: 2.5, child: _plate(Colors.indigo, 'Lv.21', aspect: 2.5)),
        IdentityMarkBox(key: const ValueKey('lv_b'), height: st.height, aspect: 2.5, child: _plate(Colors.deepPurple, 'Lv.26', aspect: 2.5)),
        IdentityMarkBox(key: const ValueKey('lv_c'), height: st.height, aspect: 2.5, child: _plate(Colors.orange.shade800, 'Lv.10', aspect: 2.5)),
      ],
    ));
    identityTags.register(IdentityTagEntry(id: 'badges', order: 0, builder: (c, s) => [for (var i = 0; i < 6; i++) SizedBox(key: ValueKey('badge$i'), width: 28, height: 28, child: ColoredBox(color: Colors.primaries[i]))]));
    identityStrip.register(IdentityStripEntry(id: 'medals', order: 0, builder: (c, s) => [const SizedBox(key: ValueKey('medal0'), width: 32, height: 32, child: ColoredBox(color: Colors.pink))]));
  }

  for (final rtl in [true, false]) {
    final tag = rtl ? 'ar' : 'en';
    group('Me tab, $tag', () {
      testWidgets('flag and ID, then the levels large, then the badges, then the status; no age, no VIP, no medals', (tester) async {
        fill();
        await pumpWalk(tester, Scaffold(body: me.UserInfoRow(user_: mine())), other: who, rtl: rtl);
        double top(String k) => tester.getTopLeft(find.byKey(ValueKey(k))).dy;
        final idRow = tester.getRect(find.byKey(const ValueKey('id_default_theme')));
        final levels = tester.getRect(find.byKey(const ValueKey('levels_default_theme')));
        final badges = tester.getRect(find.byKey(const ValueKey('badges_default_theme')));
        final bio = tester.getRect(find.text('About Omar'));
        expect(idRow.bottom, lessThanOrEqualTo(levels.top));
        expect(levels.bottom, lessThanOrEqualTo(badges.top));
        expect(badges.bottom, lessThanOrEqualTo(bio.top));
        expect(find.byKey(const ValueKey('identity_age_gender')), findsNothing, reason: 'no age');
        expect(find.byKey(const ValueKey('m_vip')), findsNothing, reason: 'no VIP mark in the row');
        expect(find.byKey(const ValueKey('medal0')), findsNothing, reason: 'no medals in Me');
        expect(find.byKey(const ValueKey('identity_id')), findsOneWidget);
        expect(find.byKey(const ValueKey('identity_flag')), findsOneWidget);
        // the levels are 18 high (IdentityTokens.meMark), all three drawn, none cut
        for (final k in ['lv_a', 'lv_b', 'lv_c']) {
          final r = tester.getRect(find.byKey(ValueKey(k)));
          expect(r.height, closeTo(18, 0.1), reason: k);
          expect(r.left, greaterThanOrEqualTo(levels.left - 0.5), reason: k);
          expect(r.right, lessThanOrEqualTo(levels.right + 0.5), reason: k);
        }
        expect(top('lv_a'), closeTo(top('lv_b'), 0.5), reason: 'one row');
        // reading order: the first plate starts at the start edge
        final a = tester.getRect(find.byKey(const ValueKey('lv_a')));
        final b = tester.getRect(find.byKey(const ValueKey('lv_b')));
        if (rtl) {
          expect(a.left, greaterThan(b.left));
        } else {
          expect(a.left, lessThan(b.left));
        }
      });

      testWidgets('three levels at 360: no overflow, none cut, and a plate is not taller than the ID chip', (tester) async {
        fill();
        identityMarks.clear();
        identityMarks.register(IdentityMarkEntry(
          id: 'levels',
          order: 10,
          builder: (c, s, st) => [for (var i = 0; i < 5; i++) IdentityMarkBox(key: ValueKey('lv$i'), height: st.height, aspect: 3.6, child: _plate(Colors.indigo, 'Lv.${20 + i}', aspect: 3.6))],
        ));
        Places.register(
          'profile.avatar_overlay',
          PlaceEntry(id: 'frame', data: {'read': (UserExtras e) => <String, Object?>{'url': 'frame.png', 'type': 'png'}}),
        );
        await pumpWalk(tester, Scaffold(body: Align(alignment: AlignmentDirectional.topStart, child: SizedBox(width: 290, child: me.UserInfoRow(user_: mine())))), other: who, rtl: rtl);
        tester.view.physicalSize = const Size(360 * 3, 800 * 3);
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'no overflow');
        expect(tester.getSize(find.byKey(const ValueKey('levels_default_theme'))).width, lessThan(230), reason: 'the narrow column of a VIP frame');
        expect(tester.getTopLeft(find.byKey(const ValueKey('lv4'))).dy, greaterThan(tester.getBottomLeft(find.byKey(const ValueKey('lv0'))).dy - 1), reason: 'the last wraps to a second line');
        final box = tester.getRect(find.byKey(const ValueKey('levels_default_theme')));
        final idChip = tester.getRect(find.byKey(const ValueKey('identity_id')));
        for (var i = 0; i < 5; i++) {
          final r = tester.getRect(find.byKey(ValueKey('lv$i')));
          expect(r.left, greaterThanOrEqualTo(box.left - 0.5), reason: 'lv$i not cut at the start');
          expect(r.right, lessThanOrEqualTo(box.right + 0.5), reason: 'lv$i not cut at the end');
          expect(r.height, lessThanOrEqualTo(idChip.height), reason: 'lv$i is not bigger than the ID chip');
        }
      });

      testWidgets('every row starts on the same edge: the name, the ID row, the levels, the badges and the status', (tester) async {
        fill();
        await pumpWalk(tester, Scaffold(body: me.UserInfoRow(user_: mine())), other: who, rtl: rtl);
        double edge(Finder f) => rtl ? tester.getRect(f).right : tester.getRect(f).left;
        final name = edge(find.text('Omar').first);
        final flag = edge(find.byKey(const ValueKey('identity_flag')).first);
        final firstLevel = edge(find.byKey(const ValueKey('lv_a')));
        final badge = edge(find.byKey(const ValueKey('badge0')));
        final bio = edge(find.byIcon(Icons.edit).first);
        for (final e in {'flag': flag, 'level': firstLevel, 'badge': badge}.entries) {
          expect(e.value, closeTo(name, 0.6), reason: '${e.key} starts where the name does');
        }
        expect(bio, closeTo(name, 0.6), reason: 'and the status');
      });

      testWidgets('levels that do not fit a line wrap to a second line at the same 18, whole', (tester) async {
        fill();
        identityMarks.clear();
        identityMarks.register(IdentityMarkEntry(
          id: 'levels',
          order: 10,
          builder: (c, s, st) => [for (var i = 0; i < 9; i++) IdentityMarkBox(key: ValueKey('lv$i'), height: st.height, aspect: 2.5, child: _plate(Colors.indigo, 'Lv.$i', aspect: 2.5))],
        ));
        await pumpWalk(tester, Scaffold(body: me.UserInfoRow(user_: mine())), other: who, rtl: rtl);
        tester.view.physicalSize = const Size(360 * 3, 800 * 3);
        await tester.pump();
        final box = tester.getRect(find.byKey(const ValueKey('levels_default_theme')));
        final first = tester.getRect(find.byKey(const ValueKey('lv0')));
        final last = tester.getRect(find.byKey(const ValueKey('lv8')));
        expect(first.height, closeTo(18 * 360 / 375, 0.1), reason: 'never shrunk, they wrap');
        expect(last.top, greaterThan(first.bottom - 1), reason: 'the last plate is on a second line');
        for (var i = 0; i < 9; i++) {
          final rr = tester.getRect(find.byKey(ValueKey('lv$i')));
          expect(rr.left, greaterThanOrEqualTo(box.left - 0.5));
          expect(rr.right, lessThanOrEqualTo(box.right + 0.5));
        }
        expect(find.byKey(const ValueKey('identity_marks_scroll')), findsNothing);
      });

      testWidgets('the text column keeps 190 dp at 360 beside an avatar in a VIP frame', (tester) async {
        fill();
        Places.register(
          'profile.avatar_overlay',
          PlaceEntry(id: 'frame', data: {'read': (UserExtras e) => <String, Object?>{'url': 'frame.png', 'type': 'png'}}),
        );
        await pumpWalk(tester, Scaffold(body: me.UserInfoRow(user_: mine())), other: who, rtl: rtl);
        tester.view.physicalSize = const Size(360 * 3, 800 * 3);
        await tester.pump();
        final column = tester.getRect(find.byKey(const ValueKey('user_name_default_theme')));
        expect(column.width, greaterThanOrEqualTo(190), reason: 'column ${column.width}');
      });

      testWidgets('picture at 360', (tester) async {
        fill();
        final key = GlobalKey();
        await pumpWalk(tester, RepaintBoundary(key: key, child: Scaffold(backgroundColor: Colors.white, body: Padding(padding: const EdgeInsets.all(12), child: me.UserInfoRow(user_: mine())))), other: who, rtl: rtl);
        tester.view.physicalSize = const Size(360 * 3, 260 * 3);
        await tester.pump();
        await expectLater(find.byKey(key), matchesGoldenFile('goldens/me_header_$tag.png'));
      });
    });
  }

  // 11-21 (owner): the level plates of the Me tab were too large and one was cut at the card edge. At every width, in both directions and with a
  // larger font, each plate is 18 (scaled) high and lies inside the text column and the screen: whatever does not fit goes to a second line.
  for (final rtl in [true, false]) {
    for (final width in [320.0, 360.0, 390.0]) {
      for (final textScale in [1.0, 1.3]) {
        testWidgets('Me levels: ${rtl ? 'ar' : 'en'} $width x$textScale: 18 high, none outside the card', (tester) async {
          fill();
          identityMarks.clear();
          identityMarks.register(IdentityMarkEntry(
            id: 'levels',
            order: 10,
            builder: (c, s, st) => [
              for (var i = 0; i < 4; i++) IdentityMarkBox(key: ValueKey('lv$i'), height: st.height, aspect: 3.0, child: _plate(Colors.indigo, 'Lv.${10 + i}', aspect: 3.0)),
              IdentityMarkBox(key: const ValueKey('lv4'), height: st.height, aspect: 6, child: _plate(Colors.teal, 'Lv.100', aspect: 6)),
            ],
          ));
          await pumpWalk(tester, Scaffold(body: Padding(padding: const EdgeInsets.all(12), child: me.UserInfoRow(user_: mine()))), other: who, rtl: rtl, textScale: textScale);
          tester.view.physicalSize = Size(width * 3, 800 * 3);
          await tester.pump();
          expect(tester.takeException(), isNull);
          final box = tester.getRect(find.byKey(const ValueKey('levels_default_theme')));
          final unit = width / 375;
          for (var i = 0; i < 5; i++) {
            final r = tester.getRect(find.byKey(ValueKey('lv$i')));
            expect(r.height, closeTo(18 * unit, 0.1), reason: 'lv$i height');
            expect(r.left, greaterThanOrEqualTo(math.max(4, box.left) - 0.5), reason: 'lv$i not cut at the left, and not glued to the edge');
            expect(r.right, lessThanOrEqualTo(math.min(width - 4, box.right) + 0.5), reason: 'lv$i not cut at the right, and not glued to the edge');
          }
          // the wrapped line is markRunGap (4, times ScreenUtil's .w) below the first
          final firstLine = tester.getRect(find.byKey(const ValueKey('lv0')));
          final below = [for (var i = 0; i < 5; i++) tester.getRect(find.byKey(ValueKey('lv$i')))].where((r) => r.top > firstLine.bottom - 1).toList();
          expect(below, isNotEmpty, reason: 'five plates with a 108 one wrap at every width');
          expect(below.map((r) => r.top).reduce(math.min) - firstLine.bottom, closeTo(4 * unit, 0.3), reason: 'runSpacing is 4 * .w');
        });
      }
    }
  }

  // the wrapped lines are 4 apart, and a wide plate (aspect 6) is drawn at its own shape, 18 high and 108 wide, never stretched or shrunk, and goes to a new line when there is no room so it does not push the plates beside it
  for (final rtl in [true, false]) {
    testWidgets('Me levels ${rtl ? 'ar' : 'en'}: lines 4 apart, a wide Lv.100 keeps its own shape at 18 high', (tester) async {
      fill();
      identityMarks.clear();
      identityMarks.register(IdentityMarkEntry(
        id: 'levels',
        order: 10,
        builder: (c, s, st) => [
          for (var i = 0; i < 4; i++) IdentityMarkBox(key: ValueKey('lv$i'), height: st.height, aspect: 3.0, child: _plate(Colors.indigo, 'Lv.${10 + i}', aspect: 3.0, key: ValueKey('plate$i'))),
          IdentityMarkBox(key: const ValueKey('lv100'), height: st.height, aspect: 6, child: _plate(Colors.teal, 'Lv.100', aspect: 6, key: const ValueKey('plate4'))),
        ],
      ));
      await pumpWalk(tester, Scaffold(body: Padding(padding: const EdgeInsets.all(12), child: me.UserInfoRow(user_: mine()))), other: who, rtl: rtl);
      tester.view.physicalSize = const Size(375 * 3, 800 * 3);
      await tester.pump();
      expect(tester.takeException(), isNull);
      final big = tester.getRect(find.byKey(const ValueKey('identity_mark_levels_4')));
      expect(big.width, closeTo(108, 0.5), reason: 'its own shape, not stretched');
      expect(big.height, closeTo(18, 0.1), reason: 'never smaller than 18');
      final first = tester.getRect(find.byKey(const ValueKey('identity_mark_levels_0')));
      final wrapped = [for (var i = 0; i < 4; i++) tester.getRect(find.byKey(ValueKey('identity_mark_levels_$i'))), big].where((r) => r.top > first.bottom - 1).toList();
      expect(wrapped, isNotEmpty, reason: 'five plates need a second line');
      final secondTop = wrapped.map((r) => r.top).reduce(math.min);
      expect(secondTop - first.bottom, closeTo(4, 0.6), reason: 'runSpacing 4');
      // the painted plates (not the boxes) are 6 apart on a line, the wide one included
      Rect drawn(int i) {
        final f = find.byKey(ValueKey('plate$i'));
        return Rect.fromPoints(tester.getTopLeft(f), tester.getBottomRight(f));
      }
      final plates = [for (var i = 0; i < 5; i++) drawn(i)];
      var checked = 0;
      for (var i = 0; i < 5; i++) {
        for (var j = i + 1; j < 5; j++) {
          if ((plates[i].top - plates[j].top).abs() > 1) continue;
          final left = plates[i].left < plates[j].left ? plates[i] : plates[j];
          final right = identical(left, plates[i]) ? plates[j] : plates[i];
          if (j != i + 1) continue;
          expect(right.left - left.right, closeTo(6, 0.6), reason: 'plates $i and $j are 6 apart, painted');
          checked++;
        }
      }
      expect(checked, greaterThanOrEqualTo(3), reason: 'at least three pairs on one line');
    });
  }

  // pictures for Khaled: 360, Arabic and English, light and dark, and one with four levels
  for (final rtl in [true, false]) {
    for (final dark in [false, true]) {
      for (final four in [false, true]) {
        if (four && dark) continue;
        final name = 'me_levels_${rtl ? 'ar' : 'en'}_${dark ? 'dark' : 'light'}${four ? '_4levels' : ''}';
        testWidgets('picture $name', (tester) async {
          fill();
          if (four) {
            identityMarks.clear();
            identityMarks.register(IdentityMarkEntry(
              id: 'levels',
              order: 10,
              builder: (c, s, st) => [
                IdentityMarkBox(height: st.height, aspect: 3.0, child: _plate(Colors.indigo, 'Lv.26', aspect: 3.0)),
                IdentityMarkBox(height: st.height, aspect: 3.0, child: _plate(Colors.deepPurple, 'Lv.21', aspect: 3.0)),
                IdentityMarkBox(height: st.height, aspect: 3.0, child: _plate(Colors.orange.shade800, 'Lv.10', aspect: 3.0)),
                IdentityMarkBox(height: st.height, aspect: 4.6, child: _plate(Colors.teal, 'Lv.100', aspect: 4.6)),
              ],
            ));
          }
          final key = GlobalKey();
          await pumpWalk(tester, RepaintBoundary(key: key, child: Scaffold(backgroundColor: dark ? const Color(0xFF14141A) : Colors.white, body: Padding(padding: const EdgeInsets.all(12), child: me.UserInfoRow(user_: mine())))), other: who, rtl: rtl, dark: dark);
          tester.view.physicalSize = const Size(360 * 3, 260 * 3);
          await tester.pump();
          await expectLater(find.byKey(key), matchesGoldenFile('goldens/$name.png'));
        });
      }
    }
  }

  // the picture inside a mark box is contained: a 44x22 picture in a box of aspect 6 stays 2:1, as high as the row, in the middle of the box (never stretched to 108 wide)
  for (final rtl in [true, false]) {
    testWidgets('Me levels ${rtl ? 'ar' : 'en'}: a picture of another shape than its box is contained, centered, never stretched', (tester) async {
      fill();
      identityMarks.clear();
      identityMarks.register(IdentityMarkEntry(
        id: 'levels',
        order: 10,
        builder: (c, s, st) => [
          IdentityMarkBox(key: const ValueKey('lv0'), height: st.height, aspect: 6, child: const SizedBox(key: ValueKey('shape'), width: 44, height: 22, child: ColoredBox(color: Colors.teal))),
        ],
      ));
      await pumpWalk(tester, Scaffold(body: Padding(padding: const EdgeInsets.all(12), child: me.UserInfoRow(user_: mine()))), other: who, rtl: rtl);
      tester.view.physicalSize = const Size(375 * 3, 800 * 3);
      await tester.pump();
      final f = find.byKey(const ValueKey('shape'));
      final drawn = Rect.fromPoints(tester.getTopLeft(f), tester.getBottomRight(f));
      final box = tester.getRect(find.byKey(const ValueKey('lv0')));
      expect(box.width, closeTo(108, 0.5));
      expect(drawn.height, closeTo(18, 0.1), reason: 'as high as the row');
      expect(drawn.width, closeTo(36, 0.1), reason: '44:22 kept, 36 wide, not 108');
      expect(drawn.center.dx, closeTo(box.center.dx, 0.1), reason: 'in the middle of its box');
    });
  }
}
