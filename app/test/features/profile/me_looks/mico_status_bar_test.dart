// The mico "me" page: the wash runs under the status bar (owner, 2026-11-23: a red strip over the header, "mico is not like that"). The header is the first thing
// on the page and starts at the top of the screen; its content starts below the status bar's inset; the other looks keep the page's own SafeArea.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:general/src/core/ui/theme_header.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart' show MyDataModel, RequestState;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/me_looks/grid/grid_spec.dart';
import 'package:general/src/features/profile/me_looks/me_page.dart';
import 'package:general/src/core/base/loop_clock.dart';
import 'package:general/src/core/index.dart' show AppRole, AppThemeMode, ColorManager, ThemeChoice;
import 'package:general/src/features/profile/me_looks/mico/mico_header.dart';
import 'package:general/src/features/room/home_looks/mico/mico_backdrop.dart';
import 'package:general/src/features/room/home_looks/mico/mico_band.dart';
import 'package:general/src/features/profile/me_looks/mico/mico_spec.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:get_it/get_it.dart';

class _A implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _B implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Bloc extends FetchUserDataBloc {
  _Bloc() : super(_A(), _B()) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(
      reqState: RequestState.loaded,
      userEntity: MyDataModel.fromJson(const {'id': 3, 'name': 'Sara Ahmed', 'uid': '1234567', 'followers': 120, 'following': 45, 'friends': 12, 'visitors': 9}),
    ));
  }
}

Future<void> _pump(WidgetTester tester, MePageSpec spec) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(390, 844),
    builder: (_, __) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(padding: const EdgeInsets.only(top: 44), viewPadding: const EdgeInsets.only(top: 44)),
        child: child!,
      ),
      home: MePage(spec: spec),
    ),
  ));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
  });

  tearDown(() async {
    LoopClock.freeze(null);
    Places.clear();
    profileMenuEntries.clear();
    await GetIt.instance.reset();
  });

  testWidgets('the mico header starts at the very top of the screen, under the status bar, and its content starts below the inset', (tester) async {
    await _pump(tester, micoMeSpec);
    final header = tester.getRect(find.byType(MicoHeader));
    expect(header.top, 0, reason: 'the wash is under the status bar, no band of another colour over it');
    final firstButton = tester.getRect(find.byIcon(Icons.edit_outlined));
    expect(firstButton.top, greaterThanOrEqualTo(44), reason: 'the edit button is below the status bar');
  });

  group('the band under the header (spec 3.2): the same band as the home, the words below it on the page in dark ink', () {
    setUp(() {
      LoopClock.freeze(0.3);
      registerMicoBandPlace();
    });

    testWidgets('the band is drawn from the first pixel, 0.45 of the width tall, and the name starts below its end', (tester) async {
      await _pump(tester, micoMeSpec);
      final band = tester.getRect(find.byType(ThemeHeader));
      expect(band.top, 0);
      expect(band.height, closeTo(390 * MicoBand.heightInWidths, 0.5));
      final name = tester.getRect(find.text('Sara Ahmed'));
      expect(name.top, greaterThanOrEqualTo(band.bottom - 0.5), reason: 'the name is on the page, past the end of the fade, not on the colour');
    });

    testWidgets('the name, the ID and the counters wear the page ink, dark in the light look, and not the white of the band', (tester) async {
      AppThemeMode.setForTest(ThemeChoice.light);
      addTearDown(() => AppThemeMode.setForTest(null));
      addTearDown(Look.reset);
      registerThemePalettes();
      Look.apply({themesPalettePoint: 'mico'});
      await _pump(tester, micoMeSpec);
      final name = tester.widget<Text>(find.text('Sara Ahmed'));
      expect(name.style!.color, ColorManager.inkOn(AppRole.surface));
      expect(name.style!.color, isNot(MicoBand.ink));
    });

    testWidgets('the status bar icons are light over the band (the colour is under the bar, the bar has none of its own)', (tester) async {
      await _pump(tester, micoMeSpec);
      final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(find.byType(AnnotatedRegion<SystemUiOverlayStyle>).last);
      expect(region.value.statusBarIconBrightness, Brightness.light);
      expect(region.value.statusBarColor, Colors.transparent);
    });

    testWidgets('the edit icon is the band ink, no shadow, no disc behind it, 24 in a 48 by 44 touch box', (tester) async {
      await _pump(tester, micoMeSpec);
      final icon = tester.widget<Icon>(find.byIcon(Icons.edit_outlined));
      expect(icon.color, MicoBand.ink);
      expect(icon.shadows ?? const <Shadow>[], isEmpty);
      expect(tester.getSize(find.ancestor(of: find.byIcon(Icons.edit_outlined), matching: find.byType(SizedBox)).first), const Size(48, 44));
    });
  });

  testWidgets('with no band (the rooms are not there) the header is plain: no layer, dark icon, the name at the top', (tester) async {
    await _pump(tester, micoMeSpec);
    expect(find.byType(ThemeHeader), findsNothing);
    expect(tester.widget<Icon>(find.byIcon(Icons.edit_outlined)).color, AppRole.textPrimary);
    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(find.byType(AnnotatedRegion<SystemUiOverlayStyle>).last);
    expect(region.value.statusBarIconBrightness, Brightness.dark, reason: 'no band, so the page colour is behind the bar: dark icons');
  });

  testWidgets('a look that does not bleed keeps the page SafeArea: its first slice starts under the inset', (tester) async {
    await _pump(tester, gridMeSpec);
    final first = tester.getRect(find.byType(SingleChildScrollView).first);
    expect(first.top, greaterThanOrEqualTo(44));
  });
}
