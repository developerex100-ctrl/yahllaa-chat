import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:general/src/features/profile/presentation/visitor_profile/widgets/visitor_profile_header.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/presentation/common/profile_full_cover.dart';
import 'package:general/src/features/profile/presentation/common/profile_image_sizes.dart';
import 'package:hive/hive.dart';

import 'profile_walk_harness.dart';

/// The real header of a visited profile is 38% of the screen height whatever the covers are (none, or a set): the page does not jump
/// when the covers change or swipe. The 0.38 is written here on purpose (it is the size the upload sheets promise: 1080x890 on a
/// 1080x2340 phone), so a change of the factor in the header fails this test.
///
/// Mutation: double the factor in `ProfileImageSizes.headerHeightFactor` and both cases fail.
void main() {
  late Directory tmp;
  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('header_height_test');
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
  tearDown(walkTearDown);

  final covers = [
    {'id': 1, 'img': 'http://localhost/a.png'},
    {'id': 2, 'img': 'http://localhost/b.png'},
  ];

  for (final c in [
    ('no cover', <Map<String, Object?>>[]),
    ('two covers', covers),
  ]) {
    testWidgets('${c.$1}: the header is 38% of the screen height', (
      tester,
    ) async {
      final who = {...otherFull, 'multi_images': c.$2};
      await pumpWalk(tester, visitorOf(who, mine: false), other: who);
      final header = find.byType(VisitorProfileHeader);
      expect(header, findsOneWidget);
      expect(
        find.byType(ProfileFullCover),
        c.$2.isEmpty ? findsNothing : findsWidgets,
      );
      expect(
        tester.getSize(header).height,
        closeTo(ScreenUtil().screenHeight * 0.38, 0.01),
      );
      expect(ScreenUtil().screenHeight, closeTo(812, 0.01));
      // the block is as tall as what it holds, anchored to the bottom: in a page that gave it a bounded height a max Column would stretch it
      final column = tester.widget<Column>(find.descendant(of: find.byType(ProfileIdentityScrim), matching: find.byType(Column)).first);
      expect(column.mainAxisSize, MainAxisSize.min);
      final scrim = tester.getRect(find.byType(ProfileIdentityScrim));
      expect(scrim.bottom, closeTo(tester.getRect(header).bottom, 0.5), reason: 'anchored to the bottom of the header');
    });
  }

  Widget dot(String key, {double w = 40, double h = 20}) => SizedBox(key: ValueKey(key), width: w, height: h);

  void fillSlots({int tags = 0}) {
    identityMarks.register(IdentityMarkEntry(id: 'lead', order: 0, builder: (c, s, st) => [IdentityMarkBox(height: st.height, aspect: 1, child: dot('lead', w: 88, h: 88))]));
    identityMarks.register(IdentityMarkEntry(id: 'levels', order: 10, builder: (c, s, st) => [IdentityMarkBox(height: st.height, aspect: 2.5, child: dot('lv', w: 55, h: 22))]));
    identityStrip.register(IdentityStripEntry(id: 'medals', order: 0, builder: (c, s) => [dot('medal', w: 32, h: 32)]));
    if (tags > 0) identityTags.register(IdentityTagEntry(id: 'badges', order: 0, builder: (c, s) => [for (var i = 0; i < tags; i++) dot('tag$i', w: 28, h: 28)]));
  }

  tearDown(() {
    identityMarks.clear();
    identityTags.clear();
    identityStrip.clear();
  });

  testWidgets('the real header keeps the cover dots band under the identity block', (tester) async {
    fillSlots();
    final who = {...otherFull, 'multi_images': covers};
    await pumpWalk(tester, visitorOf(who, mine: false), other: who);
    final header = tester.getRect(find.byType(VisitorProfileHeader));
    final block = tester.getRect(find.byType(IdentityHeaderBlock));
    expect(header.bottom - block.bottom, greaterThanOrEqualTo(ProfileImageSizes.coverDotsBand.h), reason: 'the dots sit in the band under the block, on no row');
  });

  testWidgets('with a taller block (88 lead, badges, medals) the real header grows past 38% and the block is whole', (tester) async {
    fillSlots(tags: 40);
    final who = {...otherFull, 'multi_images': covers};
    // a large system text size makes the name line and the badge cap taller
    await pumpWalk(tester, visitorOf(who, mine: false), other: who, textScale: 1.6);
    final header = tester.getRect(find.byType(VisitorProfileHeader));
    expect(header.height, greaterThan(ScreenUtil().screenHeight * 0.38 + 1), reason: 'it grows with its content: ${header.height}');
    final scrim = tester.getRect(find.byType(ProfileIdentityScrim));
    expect(scrim.top, greaterThanOrEqualTo(header.top - 0.5), reason: 'nothing of the block is cut off at the top');
    expect(scrim.bottom, closeTo(header.bottom, 0.5));
    expect(tester.getRect(find.byKey(const ValueKey('lead'))).height, closeTo(88, 0.5));
  });
}
