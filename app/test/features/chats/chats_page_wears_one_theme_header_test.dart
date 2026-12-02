import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/chats/presentation/chats/view/chats_page.dart';
import 'package:general/src/features/themes/themes_palettes.dart';

const _pagePath = 'lib/src/features/chats/presentation/chats/view/chats_page.dart';

Widget _page({required bool ownHeader}) => ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: DefaultTabController(
          length: 2,
          child: ChatsHeaderBackdrop(
            ownHeader: ownHeader,
            child: AppScaffold(
              backgroundColor: ColorManager.transparent,
              appBar: AppTabsAppBar(tabs: const [AppHeaderTab(label: 'All'), AppHeaderTab(label: 'Groups')]),
              body: const SizedBox(),
            ),
          ),
        ),
      ),
    );

void main() {
  setUp(() {
    lookRegistry.clear();
    registerThemePalettes();
    Look.reset();
    Look.apply({themesPalettePoint: 'mico'});
  });
  tearDown(() {
    Look.reset();
    lookRegistry.clear();
  });

  testWidgets('chats page under mico: ONE ThemeHeader and no hard-edged bar fill', (tester) async {
    tester.view.physicalSize = const Size(390, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_page(ownHeader: false));
    await tester.pump();
    expect(find.byType(ThemeHeader), findsOneWidget);
    expect(find.byKey(const ValueKey('page_header_fill')), findsNothing, reason: 'the bar paints no fill of its own over the header: that fill ends at the bar edge');
  });

  testWidgets('chats page draws the header itself when the scaffold does not (selection, loading): still ONE', (tester) async {
    tester.view.physicalSize = const Size(390, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => const MaterialApp(
        home: ChatsHeaderBackdrop(ownHeader: true, child: AppScaffold(showAppBar: false, backgroundColor: ColorManager.transparent, body: SizedBox())),
      ),
    ));
    await tester.pump();
    expect(find.byType(ThemeHeader), findsOneWidget);
  });

  test('the chats page uses the one header and none of its own', () {
    final page = File(_pagePath).readAsStringSync();
    expect(page, contains('ChatsHeaderBackdrop('));
    expect(page, isNot(contains('BackgroundImgWidget(')));
    expect(page, isNot(contains('PageHeaderPaint')));
    expect(page, isNot(contains('bandGradient')));
  });
}
