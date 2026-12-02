import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/user_model.dart';
import 'package:general/src/features/profile/presentation/profile/view/profile_screen.dart' as me;

import 'profile_walk_harness.dart';

/// The big profile: one identity block under the avatar. The badges sit beside the name; under it one row of the flag, the age and sex and the ID;
/// under that the VIP and the levels; under them the medals. A part nobody fills takes no room.
/// The "Me" tab: the row, the status, then the badges under the status.
void main() {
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

  Widget dot(String key, {double w = 40}) => SizedBox(key: ValueKey(key), width: w, height: 20);

  testWidgets('the name is alone on its line and the age, flag and ID are one row under it', (tester) async {
    Places.register('user.flag', PlaceEntry(id: 'flag', data: {'builder': (BuildContext c, Map<String, Object?> a) => const SizedBox(key: ValueKey('flag'), width: 24, height: 16)}));
    await pumpWalk(tester, visitorOf(who, mine: false), other: who);

    final name = tester.getRect(find.text('${who['name']}').first);
    final age = tester.getRect(find.byKey(const ValueKey('identity_age_gender')));
    final flag = tester.getRect(find.byKey(const ValueKey('flag')));
    final id = tester.getRect(find.byKey(const ValueKey('identity_id')));
    expect(age.top, greaterThanOrEqualTo(name.bottom), reason: 'the badge is under the name, not beside it');
    expect(flag.top, greaterThanOrEqualTo(name.bottom));
    expect(find.text('Egypt'), findsNothing, reason: 'the country is not a personal trait');
    // one row: the three chips are centred on the same line, flag then age then ID
    expect(age.center.dy, closeTo(id.center.dy, 1));
    expect(flag.center.dy, closeTo(id.center.dy, 1));
    expect(flag.left, lessThan(age.left));
    expect(age.left, lessThan(id.left));
  });

  testWidgets('the badges are beside the name, the VIP and levels under the ID row, the medals under them', (tester) async {
    identityMarks.register(IdentityMarkEntry(id: 'vip', order: 0, builder: (c, s, st) => [dot('vip', w: 20)]));
    identityMarks.register(IdentityMarkEntry(id: 'levels', order: 10, builder: (c, s, st) => [dot('lv_send', w: 20), dot('lv_recv', w: 20), dot('lv_charge', w: 20)]));
    identityTags.register(IdentityTagEntry(id: 'badges', order: 0, builder: (c, s) => [dot('badge_1', w: 28), dot('badge_2', w: 28)]));
    identityStrip.register(IdentityStripEntry(id: 'medals', order: 0, builder: (c, s) => [dot('medals', w: 120)]));
    await pumpWalk(tester, visitorOf(who, mine: false), other: who);

    final name = tester.getRect(find.byKey(const ValueKey('identity_header_name')));
    final badge = tester.getRect(find.byKey(const ValueKey('badge_1')));
    expect(badge.center.dy, closeTo(name.center.dy, 6), reason: 'the badges are on the name line');
    final id = tester.getRect(find.byKey(const ValueKey('identity_id')));
    expect(id.top, greaterThanOrEqualTo(name.bottom));
    for (final k in ['vip', 'lv_send', 'lv_recv', 'lv_charge']) {
      expect(tester.getRect(find.byKey(ValueKey(k))).top, greaterThanOrEqualTo(id.bottom), reason: '$k is under the ID row');
    }
    final charge = tester.getRect(find.byKey(const ValueKey('lv_charge')));
    final medals = tester.getRect(find.byKey(const ValueKey('medals')));
    expect(medals.top, greaterThanOrEqualTo(charge.bottom));
  });

  Color? fillOf(String key) {
    for (final e in find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Container)).evaluate()) {
      final d = (e.widget as Container).decoration;
      if (d is BoxDecoration && d.color != null) return d.color;
    }
    return null;
  }

  testWidgets('the chips of the big profile sit on its photo (dark scrim)', (tester) async {
    await pumpWalk(tester, visitorOf(who, mine: false), other: who);
    expect(fillOf('identity_age_gender'), AppRole.coverScrimStrong);
  });

  testWidgets('the chips of the Me tab sit on the card', (tester) async {
    await pumpWalk(tester, Scaffold(body: me.UserInfoRow(user_: mine())), other: who);
    expect(fillOf('identity_id'), ColorManager.fieldFill);
  });

  testWidgets('a country the user hid is still drawn on the big profile', (tester) async {
    Places.register('user.flag', PlaceEntry(id: 'flag', data: {'builder': (BuildContext c, Map<String, Object?> a) => const SizedBox(key: ValueKey('flag'), width: 24, height: 16)}));
    final hidden = {...who, 'country_hidden': true};
    await pumpWalk(tester, visitorOf(hidden, mine: false), other: hidden);
    expect(find.byKey(const ValueKey('flag')), findsOneWidget);
  });

  testWidgets('no feature fills the badges and the medals: they draw nothing', (tester) async {
    await pumpWalk(tester, visitorOf(who, mine: false), other: who);

    expect(find.byKey(const ValueKey('identity_header_name_scroll')), findsNothing);
    expect(tester.getSize(find.byKey(const ValueKey('identity_header_marks'))).height, 0);
    expect(tester.getSize(find.byKey(const ValueKey('identity_header_strip'))).height, 0);
  });

  group('the Me tab', () {
    testWidgets('the ID row, then the badges, then the status line', (tester) async {
      identityTags.register(IdentityTagEntry(id: 'badges', order: 0, builder: (c, s) => [dot('badge_1', w: 28)]));
      await pumpWalk(tester, Scaffold(body: me.UserInfoRow(user_: mine())), other: who);

      final id = tester.getRect(find.byKey(const ValueKey('identity_id')));
      final bio = tester.getRect(find.text('About Omar'));
      final badge = tester.getRect(find.byKey(const ValueKey('badge_1')));
      expect(id.bottom, lessThanOrEqualTo(badge.top), reason: 'the ID row is above the badges');
      expect(badge.bottom, lessThanOrEqualTo(bio.top), reason: 'the badges are above the status');
    });

    testWidgets('more badges than two lines scroll inside the two lines, they do not push the page', (tester) async {
      identityTags.register(IdentityTagEntry(id: 'badges', order: 0, builder: (c, s) => [for (var i = 0; i < 40; i++) dot('b$i', w: 28)]));
      await pumpWalk(tester, Scaffold(body: me.UserInfoRow(user_: mine())), other: who);

      expect(find.byKey(const ValueKey('identity_tags_scroll')), findsOneWidget);
      final box = tester.getSize(find.byKey(const ValueKey('badges_default_theme')));
      expect(box.height, lessThan(80), reason: 'two lines of 28 plus the gap, not forty badges');
    });

    testWidgets('nobody fills the badges: nothing under the status', (tester) async {
      await pumpWalk(tester, Scaffold(body: me.UserInfoRow(user_: mine())), other: who);
      expect(tester.getSize(find.byKey(const ValueKey('badges_default_theme'))).height, 0);
    });
  });
}
