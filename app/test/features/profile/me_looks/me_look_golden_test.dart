// The "me" tab in each of its four looks, drawn with a real font and held to the pixel: light and dark x ar (rtl) and en (ltr) x a
// 360 and a 390 dp phone x text scale 1.0 and 1.3. The goldens were recorded on the code from before the looks moved from the themes feature
// into the profile feature (`git archive 9b5c0c339`, only me_look_subject.dart differing), so a move that changes a pixel fails here.
//
// Refresh after an intended change:  flutter test test/features/profile/me_looks --update-goldens
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/core/base/loop_clock.dart';
import 'package:general/src/features/room/home_looks/mico/mico_backdrop.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/profile_header_action.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart' show RequestState, MyDataModel, AppThemeMode, ThemeChoice;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';

import '../../../support/golden_fonts.dart';
import 'me_look_subject.dart';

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
      userEntity: MyDataModel.fromJson(const {
        'id': 3,
        'name': 'Sara Ahmed',
        'uid': '1234567',
        'followers': 120,
        'following': 45,
        'friends': 12,
        'visitors': 9,
      }),
    ));
  }
}

/// One row of each kind the looks name by id (me_menu_table.dart), plus one nobody names, so every look draws its own
/// icon, title and spot for them.
void _rows() {
  var order = 1;
  for (final id in const [
    'wallet',
    'level',
    'agency',
    'charge_agency',
    'cp',
    'family',
    'bag',
    'invite_code',
    'customer_service',
    'mall',
    'vip',
    'nobody_names_me',
  ]) {
    profileMenuEntries.register(ProfileMenuEntry(
      id: id,
      order: order++,
      feature: 'fake',
      titleKey: 'Row $id',
      iconBuilder: (_) => Container(width: 24, height: 24, color: const Color(0xFF7E57C2)),
      onTap: (_) {},
    ));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadGoldenFonts();
  });

  tearDown(() async {
    LoopClock.freeze(null);
    AppThemeMode.setForTest(null);
    meLookTearDown();
    Places.clear();
    profileMenuEntries.clear();
    profileHeaderActions.clear();
    await GetIt.instance.reset();
  });

  for (final look in meLooks) {
    for (final mode in [ThemeChoice.light, ThemeChoice.dark]) {
      for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
        for (final (width, scale) in [(360.0, 1.0), (390.0, 1.0), (360.0, 1.3), (390.0, 1.3)]) {
          final name = 'me_${look}_${mode.name}_${dir == TextDirection.rtl ? 'ar' : 'en'}_${width.toInt()}${scale == 1.0 ? '' : '_x13'}';
          testWidgets(name, (tester) async {
            AppThemeMode.setForTest(mode);
            GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
            _rows();
            meLookSetUp(look);
            // the mico look wears the band of the home (the rooms' place), held on one phase of the loop
            LoopClock.freeze(0.3);
            if (look == 'mico') {
              registerMicoBandPlace();
              // the counters under the ID are drawn when the relations place is there
              Places.register('social.relations', const PlaceEntry(id: 'golden', feature: 'social', data: {}));
            }
            final prev = FlutterError.onError;
            FlutterError.onError = (d) {
              if (d.exceptionAsString().contains('overflowed')) return;
              prev?.call(d);
            };
            addTearDown(() => FlutterError.onError = prev);
            tester.view.physicalSize = Size(width, 1500);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            final key = GlobalKey();
            await tester.pumpWidget(RepaintBoundary(
              key: key,
              child: ScreenUtilInit(
                designSize: const Size(375, 812),
                builder: (_, __) => MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: goldenTheme(ThemeData(brightness: mode == ThemeChoice.dark ? Brightness.dark : Brightness.light)),
                  builder: (context, c) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                    child: Directionality(textDirection: dir, child: c!),
                  ),
                  home: meLookPage(look),
                ),
              ),
            ));
            await tester.pump();
            // pictures decode off the test clock: give them real time, then draw once more
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 800)));
            await tester.pump(const Duration(milliseconds: 300));
            await expectLater(find.byKey(key), matchesGoldenFile('goldens/$name.png'));
          });
        }
      }
    }
  }

  // the mico page on a phone with a status bar (44 of inset): the band runs under it, no band of another colour on top
  for (final mode in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('me_mico_${mode.name}_ar_360_inset', (tester) async {
      AppThemeMode.setForTest(mode);
      GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
      _rows();
      meLookSetUp('mico');
      LoopClock.freeze(0.3);
      registerMicoBandPlace();
      Places.register('social.relations', const PlaceEntry(id: 'golden', feature: 'social', data: {}));
      final prev = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) return;
        prev?.call(d);
      };
      addTearDown(() => FlutterError.onError = prev);
      tester.view.physicalSize = const Size(360, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: goldenTheme(ThemeData(brightness: mode == ThemeChoice.dark ? Brightness.dark : Brightness.light)),
            builder: (context, c) => MediaQuery(
              data: MediaQuery.of(context).copyWith(padding: const EdgeInsets.only(top: 44), viewPadding: const EdgeInsets.only(top: 44)),
              child: Directionality(textDirection: TextDirection.rtl, child: c!),
            ),
            home: meLookPage('mico'),
          ),
        ),
      ));
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 800)));
      await tester.pump(const Duration(milliseconds: 300));
      await expectLater(find.byKey(key), matchesGoldenFile('goldens/me_mico_${mode.name}_ar_360_inset.png'));
    });
  }
}
