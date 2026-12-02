// The big profile of the user himself draws the badges beside the name and the medals row under the levels, from the keys the server answers:
// the medals from `achievement_images` of the user answer, the badges from the `badges/shown` batch (`shown`). Both rows are there when the data is.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/user_model.dart';
import 'package:general/src/features/achievement/medals_identity_strip.dart';
import 'package:general/src/features/badges/badges_module.dart';
import 'package:general/src/features/badges/view/badge_art.dart';

import 'package:hive/hive.dart';

import 'package:general/src/features/profile/presentation/profile/view/profile_screen.dart' as meTab;

import '../../support/golden_fonts.dart';
import 'profile_walk_harness.dart';

void main() {
  late Directory tmp;
  setUpAll(() async {
    await loadGoldenFonts();
    tmp = await Directory.systemTemp.createTemp('header_medals_test');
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
    identityDataSources.clear();
    await walkTearDown();
  });

  Map<String, Object?> who({List<String>? medals}) => {
        ...otherFull,
        'gender': 1,
        'country': {'id': 1, 'iso': 'EG', 'e_name': 'Egypt'},
        'profile': {'joined_at': '2026-01-02', 'gender': 1, 'age': 30, 'birthday': '1995-05-05', 'image': ''},
        if (medals != null) 'achievement_images': medals,
      };

  void fillFeatures({required List<Map<String, Object?>> shown}) {
    identityStrip.register(medalsStripEntry);
    identityTags.register(badgesIdentityEntry);
    identityDataSources.register(IdentityDataSource(
      id: 'badges',
      order: 0,
      feature: 'badges',
      load: (ids) async => {for (final i in ids) i: <String, Object?>{'shown': shown}},
    ));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('3 medals and 2 badges: the medals row and the badges beside the name are both drawn on my own profile', (tester) async {
    final me = who(medals: ['m1.png', 'm2.png', 'm3.png']);
    fillFeatures(shown: [
      {'id': 1, 'image': 'b1.png', 'image_type': 'png', 'aspect': 1},
      {'id': 2, 'image': 'b2.png', 'image_type': 'png', 'aspect': 2},
    ]);
    await pumpWalk(tester, visitorOf(me, mine: true), me: me);
    await settle(tester);

    for (final u in ['m1.png', 'm2.png', 'm3.png']) {
      expect(find.byKey(ValueKey('identity_medal_$u')), findsOneWidget, reason: 'medal $u');
    }
    expect(tester.getSize(find.byKey(const ValueKey('identity_header_strip'))).height, greaterThan(0), reason: 'the medals row takes room');
    expect(find.byKey(const ValueKey('identity_header_name_scroll')), findsOneWidget, reason: 'the name run has the badges beside it');
    expect(find.byType(BadgeArt), findsNWidgets(2));
  });

  testWidgets('an empty achievement_images (what the me answer carries today) draws no medals row', (tester) async {
    final me = who(medals: const []);
    fillFeatures(shown: const []);
    await pumpWalk(tester, visitorOf(me, mine: true), me: me);
    await settle(tester);
    expect(tester.getSize(find.byKey(const ValueKey('identity_header_strip'))).height, 0);
  });

  testWidgets('the Me tab: the badges come from the identity directory under the levels; no medals, no age', (tester) async {
    final me = who(medals: ['m1.png', 'm2.png', 'm3.png']);
    fillFeatures(shown: [
      {'id': 1, 'image': 'b1.png', 'image_type': 'png', 'aspect': 1},
      {'id': 2, 'image': 'b2.png', 'image_type': 'png', 'aspect': 2},
    ]);
    await pumpWalk(tester, Scaffold(body: meTab.UserInfoRow(user_: UserModel.fromJson(me))), other: me);
    await settle(tester);
    expect(find.byType(BadgeArt), findsNWidgets(2));
    expect(find.byKey(const ValueKey('identity_medal_m1.png')), findsNothing);
    expect(find.byKey(const ValueKey('identity_age_gender')), findsNothing);
  });

  testWidgets('picture: my profile at 360, Arabic, with the badges beside the name and the medals row (neutral pictures)', (tester) async {
    final me = {...who(), 'name': 'Omar'};
    identityMarks.register(IdentityMarkEntry(
      id: 'levels',
      order: 10,
      builder: (c, s, st) => [
        for (final (i, c) in [Colors.indigo, Colors.deepPurple, Colors.orange.shade800].indexed)
          IdentityMarkBox(height: st.height, aspect: 2.8, child: SizedBox(width: 56, height: 20, child: DecoratedBox(decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(10)), child: Center(child: Text('Lv.${10 + i}', style: const TextStyle(color: Colors.white, fontSize: 9)))))),
      ],
    ));
    identityTags.register(IdentityTagEntry(id: 'badges', order: 0, builder: (c, s) => [for (var i = 0; i < 2; i++) SizedBox(width: 28, height: 28, child: ColoredBox(color: Colors.primaries[i + 3]))]));
    identityStrip.register(IdentityStripEntry(id: 'medals', order: 10, builder: (c, s) => [for (var i = 0; i < 3; i++) SizedBox(width: 32, height: 32, child: ColoredBox(color: Colors.primaries[i + 6]))]));
    final key = GlobalKey();
    await pumpWalk(tester, RepaintBoundary(key: key, child: visitorOf(me, mine: true)), me: me, rtl: true);
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    await tester.pump(const Duration(milliseconds: 100));
    await expectLater(find.byKey(key), matchesGoldenFile('goldens/my_profile_medals_badges_ar.png'));
  });
}
