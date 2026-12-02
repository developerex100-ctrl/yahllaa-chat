import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/ui/app_text_field.dart';
import 'package:general/src/features/moment/presentation/moment_nav_tab.dart';
import 'package:general/src/features/moment/presentation/view/moment_page.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'moment_walk_harness.dart';

// The search bar above the moments feed lies on the theme's header, so it is see-through (overHeader), not a solid grey fill.
void main() {
  setUpAll(loadWalkFonts);
  setUp(() {
    walkSetUp();
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });
  tearDown(walkTearDown);

  testWidgets('the moments search entry is built with overHeader: true', (tester) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment(images: const ['a.jpg'])]);
    await pumpWalk(tester, const MomentPage());
    enterMomentTab();
    await settle(tester);
    final field = tester.widget<AppSearchField>(find.descendant(of: find.byKey(const ValueKey('moment_search_entry')), matching: find.byType(AppSearchField)));
    expect(field.overHeader, isTrue);
  });
}
