import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/live/live_config.dart';
import 'package:general/src/features/room/home_looks/header_tabs/widgets/bar_games_header_bar.dart';
import 'package:general/src/features/room/home_looks/shared/themed_home_page.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/room/room_config.dart';

import 'home_tabs_registration.dart';

// Audit 11-19 (asri home): the strip is a scrollable TabBar next to two 30 dp icons; with the kit's 16 dp of room each side of a label the tabs were wider than what
// is left of a phone, so the page opened with its first tab ("Discover") cut at the start ("over"). Every tab must be inside the strip when the page opens, in
// both reading directions, on the narrowest phone the golden harness uses (390) and on a 360 one.
class _NoBloc implements HomeBloc {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    homeTabs.clear();
    Places.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = false;
    liveEnabled.value = false;
  });

  for (final width in [390.0, 360.0]) {
    for (final dir in TextDirection.values) {
      testWidgets('width $width $dir: every tab of the asri header is whole inside the strip at open', (tester) async {
        await tester.runAsync(() async {
          final font = FontLoader('AppFont')
            ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Regular.ttf'))
            ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Medium.ttf'))
            ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Bold.ttf'));
          await font.load();
        });
        homeTabs.clear();
        registerAllHomeTabs();
        RoomConfig.audioRoomsEnabled = true;
        liveEnabled.value = true;
        ConstantsManager.defaultScreen = '';
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final labels = ThemedHomePage.tabLabels;
        final controller = TabController(length: labels.length, vsync: const TestVSync(), initialIndex: labels.length > 2 ? 2 : 0);
        addTearDown(controller.dispose);
        await tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            theme: LightTheme.theme,
            home: Directionality(
              textDirection: dir,
              child: Scaffold(body: BarGamesHeaderBar(controller: controller, bloc: _NoBloc())),
            ),
          ),
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        final strip = tester.getRect(find.byType(TabBar));
        for (final label in labels) {
          final word = find.descendant(of: find.byType(TabBar), matching: find.text(label));
          expect(word, findsOneWidget, reason: 'the strip draws $label');
          final r = tester.getRect(word);
          expect(r.left, greaterThanOrEqualTo(strip.left - 0.5), reason: '$label starts before the strip: $r in $strip');
          expect(r.right, lessThanOrEqualTo(strip.right + 0.5), reason: '$label ends after the strip: $r in $strip');
        }
      });
    }
  }
}
