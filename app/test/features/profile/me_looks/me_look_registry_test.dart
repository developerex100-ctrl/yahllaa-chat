// The "me" page asks the look registry at build time: an unknown look, an unregistered one and a closed gate all draw the profile's own
// page, and a change of the active theme redraws a page that is already open.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/features/profile/profile_me_looks.dart';

Widget _page() => Directionality(
      textDirection: TextDirection.ltr,
      child: const ProfileMeLooked(classic: Text('CLASSIC')),
    );

void main() {
  setUp(registerProfileMeLooks);
  tearDown(() {
    Look.reset();
    lookRegistry.clear();
  });

  test('the point is the text the server declares, and the looks the profile feature registers are the ones it declares (the gift themes nuo and snapy are skeletons that stand on the grid page)', () {
    expect(profileMePoint, 'profile.me');
    final ids = lookRegistry.all.where((e) => e.point == profileMePoint).map((e) => e.look).toSet();
    expect(ids, {'header_art', 'grid', 'chips', 'mico', 'nuo', 'snapy'}, reason: 'classic is the default and is never registered');
  });

  for (final look in ['header_art', 'grid', 'chips', 'mico', 'nuo', 'snapy']) {
    test('$look has a builder', () {
      Look.apply({profileMePoint: look});
      expect(Look.of<ProfileMeLook>(profileMePoint), isNotNull);
    });
  }

  testWidgets('no choice, an unknown look and an unregistered look all draw the classic page', (tester) async {
    await tester.pumpWidget(_page());
    expect(find.text('CLASSIC'), findsOneWidget);

    Look.apply({profileMePoint: 'neon'});
    await tester.pump();
    expect(find.text('CLASSIC'), findsOneWidget);

    lookRegistry.clear();
    Look.apply({profileMePoint: 'grid'});
    await tester.pump();
    expect(find.text('CLASSIC'), findsOneWidget);
  });

  testWidgets('a look chosen while the page is open replaces it, and removing the choice brings the classic page back', (tester) async {
    lookRegistry.register(LookRegistration<ProfileMeLook>(point: profileMePoint, look: 'probe', value: () => const Text('PROBE')));
    await tester.pumpWidget(_page());
    expect(find.text('CLASSIC'), findsOneWidget);

    Look.apply({profileMePoint: 'probe'});
    await tester.pump();
    expect(find.text('PROBE'), findsOneWidget);
    expect(find.text('CLASSIC'), findsNothing);

    Look.apply(const {});
    await tester.pump();
    expect(find.text('CLASSIC'), findsOneWidget);
  });

  testWidgets('a look of another point does not draw this page, and a closed gate draws the classic page', (tester) async {
    lookRegistry.register(LookRegistration<ProfileMeLook>(point: profileMePoint, look: 'probe', value: () => const Text('PROBE')));
    await tester.pumpWidget(_page());
    Look.apply(const {'moment.wording': 'probe'});
    await tester.pump();
    expect(find.text('CLASSIC'), findsOneWidget);

    Look.apply({profileMePoint: 'probe'});
    Look.isOpen = () => false;
    Look.apply({profileMePoint: 'probe', 'x.y': 'z'});
    await tester.pump();
    expect(find.text('CLASSIC'), findsOneWidget);
  });

  test('no screen reads the old path: the theme no longer carries a profile page, the look does', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final s = f.readAsStringSync();
      if (s.contains('currentTheme.profile') || s.contains('.profile?.call()')) offenders.add(f.path);
    }
    expect(offenders, isEmpty);
  });

  test('the base names no look of the page: not as text, not as a constant', () {
    final offenders = <String>[];
    for (final f in Directory('lib/src/core').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final s = f.readAsStringSync();
      for (final id in ['header_art', 'grid', 'chips', 'classic']) {
        if (s.contains("'$id'") || s.contains('"$id"')) offenders.add('${f.path}: $id');
      }
      for (final id in ['headerArt', 'classicCard', 'gridMenu', 'chipsList']) {
        if (s.contains(id)) offenders.add('${f.path}: $id');
      }
    }
    expect(offenders, isEmpty);
  });

  test('the themes feature registers no look of the page and has no profile screen: the profile owns the point, the looks and the screens', () {
    final offenders = <String>[];
    for (final f in Directory('lib/src/features/themes').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final s = f.readAsStringSync();
      if (s.contains('profileMePoint') || s.contains("'profile.me'") || s.contains('ProfileMeLook')) offenders.add(f.path);
    }
    expect(offenders, isEmpty);
    for (final f in Directory('lib/src/features/themes').listSync(recursive: true).whereType<File>().where((f) => f.path.contains('profile'))) {
      offenders.add(f.path);
    }
    expect(offenders, isEmpty, reason: 'no profile screen lives in the themes feature');
  });

  test('every ProfileMenuSkin(...) written in lib is one of the looks the profile declares (the five and the two gift palettes) (a typo is caught)', () {
    const declared = {'classic', profileMeHeaderArt, profileMeGrid, profileMeChips, profileMeMico, profileMeNuo, profileMeSnapy};
    final named = RegExp(r'''ProfileMenuSkin\(\s*['"]([^'"]*)['"]\s*\)''');
    final bad = <String>[];
    var seen = 0;
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      for (final m in named.allMatches(f.readAsStringSync())) {
        seen++;
        if (!declared.contains(m.group(1))) bad.add('${f.path}: ${m.group(1)}');
      }
    }
    expect(seen, greaterThan(20), reason: 'the scan reads the rows the features declare');
    expect(bad, isEmpty);
  });
}
