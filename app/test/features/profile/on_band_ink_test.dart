// Ink on the header band: what sits on the band's own colour (the loading back arrow, y~30) wears PageHeaderPaint.onBand; the header-art name (y~167, past the
// wash) stays the page ink, measured against the pixel under it. Asri light is the case that matters: dark header, light page.
import 'dart:async';

import 'package:flutter/foundation.dart' show FlutterExceptionHandler;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/menu_places.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/profile_header_action.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart' show BackgroundImgWidget, RequestState, MyDataModel, AppThemeMode, ThemeChoice, PageHeaderPaint, ColorManager, AppRole, GradientNameText;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/profile_me_looks.dart';
import 'package:general/src/features/themes/themes_palettes.dart';

import 'me_looks/me_look_subject.dart';
import 'profile_walk_harness.dart';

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
      userEntity: MyDataModel.fromJson(const {'id': 3, 'name': 'Sara Ahmed', 'uid': '1234567'}),
    ));
  }
}

const _themes = <String?>[null, 'asri', 'snapy', 'mico'];

void _apply(String? id) {
  lookRegistry.clear();
  registerThemePalettes();
  Look.reset();
  if (id != null) Look.apply({themesPalettePoint: id});
}

Color _at(List<Color> cs, double t) {
  final f = t * (cs.length - 1);
  final i = f.floor().clamp(0, cs.length - 2);
  return Color.lerp(cs[i], cs[i + 1], f - i)!;
}

/// The colour actually under a point [y] dp from the top: the band while it reaches there, else the page.
Color _under(double y) {
  final g = BackgroundImgWidget.bandGradient as LinearGradient;
  if (g.begin == Alignment.centerLeft) return y < 56 ? _at(g.colors, 0.5) : ColorManager.background;
  return _at(g.colors, (y / 220).clamp(0, 1));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() async {
    AppThemeMode.setForTest(null);
    meLookTearDown();
    Places.clear();
    profileMenuEntries.clear();
    profileHeaderActions.clear();
    await GetIt.instance.reset();
  });

  for (final id in _themes) {
    for (final dark in [false, true]) {
      final tag = '${id ?? 'no theme'} ${dark ? 'dark' : 'light'}';

      testWidgets('visitor profile loading: back arrow on the band wears onBand ($tag)', (tester) async {
        walkSetUp();
        addTearDown(walkTearDown);
        _apply(id);
        final hold = Completer<void>();
        await pumpWalk(tester, visitorOf(otherFull, mine: false), over: true, other: otherFull, hold: hold, dark: dark);
        final arrow = tester.widget<Icon>(find.byIcon(Icons.arrow_back_ios));
        expect(arrow.color, PageHeaderPaint.onBand);
        if (id == null) {
          expect(arrow.color, ColorManager.textPrimary);
        } else {
          // mico keeps its own white on the strip (owner: as MICO draws it), so it is measured against a lower floor; every other band must be readable at the arrow
          final floor = id == themePaletteMico ? 1.85 : 3.0;
          expect(ColorManager.contrastRatio(arrow.color!, _under(30)), greaterThanOrEqualTo(floor));
          expect(arrow.color, PageHeaderPaint.of(dark ? Brightness.dark : Brightness.light)!.ink);
        }
        hold.complete();
      });

      testWidgets('header-art me: a name sits past the wash and keeps the page ink ($tag)', (tester) async {
        AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
        GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
        meLookSetUp('header_art');
        registerThemePalettes();
        Look.apply({profileMePoint: 'header_art', if (id != null) themesPalettePoint: id});
        final prev = FlutterErrorHolder.take();
        addTearDown(() => FlutterErrorHolder.restore(prev));
        tester.view.physicalSize = const Size(390, 1500);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(home: meLookPage('header_art')),
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final name = tester.widget<GradientNameText>(find.descendant(of: find.byKey(const ValueKey('user_name_header_art')), matching: find.byType(GradientNameText)));
        // y ~167 dp: where the wash has faded toward the page (asri light: onBand would be 2.2:1), so the page ink is the right one
        expect(name.color, ColorManager.textPrimary);
        expect(ColorManager.contrastRatio(name.color!, _under(167)), greaterThanOrEqualTo(3));
      });
    }
  }
}

/// Overflow in a 390 dp page is not what this test is about.
class FlutterErrorHolder {
  static FlutterExceptionHandler? take() {
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) return;
      prev?.call(d);
    };
    return prev;
  }

  static void restore(FlutterExceptionHandler? prev) => FlutterError.onError = prev;
}
