// The edit and settings icons of the mico "me" header read on the colour the header really has: dark on a light header, white on a dark one, 4.5:1 (found in the
// goldens of 2026-11-28: white icons on a white header).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:general/src/core/ui/ink_on_header.dart';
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
import 'package:general/src/core/index.dart' show AppRole, AppThemeMode, BackgroundImgWidget, ColorManager, ThemeChoice;
import 'package:general/src/features/profile/me_looks/mico/mico_header.dart';
import 'package:general/src/features/room/home_looks/mico/mico_backdrop.dart';
import 'package:general/src/features/room/home_looks/mico/mico_band.dart';
import 'package:general/src/features/profile/me_looks/mico/mico_spec.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/theme_header_arts.dart';
import 'package:general/src/core/base/theme_images.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/features/room/home_looks/mico/mico_palette.dart';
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
    LoopClock.freeze(0.3);
    registerMicoBandPlace();
    lookRegistry.clear();
    registerThemePalettes();
    Look.reset();
    ThemeImages.reset();
    ThemeHeaderArts.clear();
  });

  tearDown(() async {
    AppThemeMode.setForTest(null);
    Look.reset();
    lookRegistry.clear();
    ThemeHeaderArts.clear();
    LoopClock.freeze(null);
    Places.clear();
    profileMenuEntries.clear();
    await GetIt.instance.reset();
  });

  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('the edit and settings icons read 4.5:1 on the header colour (${choice.name})', (tester) async {
      AppThemeMode.setForTest(choice);
      await _pump(tester, micoMeSpec);
      final gradient = tester.widget<Container>(find.byKey(const ValueKey('theme_header_gradient'))).decoration! as BoxDecoration;
      final top = (gradient.gradient! as LinearGradient).colors.first;
      for (final icon in [Icons.edit_outlined, Icons.settings_outlined]) {
        final ink = tester.widget<Icon>(find.byIcon(icon)).color!;
        expect(ColorManager.contrastRatio(ink, top), greaterThanOrEqualTo(4.5), reason: '$icon ink $ink on header $top (${choice.name})');
      }
    });
  }

  testWidgets('light header: the ink is dark, dark header: the ink is the white of the band', (tester) async {
    AppThemeMode.setForTest(ThemeChoice.light);
    await _pump(tester, micoMeSpec);
    expect(tester.widget<Icon>(find.byIcon(Icons.edit_outlined)).color!.computeLuminance(), lessThan(0.2));
    AppThemeMode.setForTest(ThemeChoice.dark);
    await _pump(tester, micoMeSpec);
    expect(tester.widget<Icon>(find.byIcon(Icons.edit_outlined)).color, MicoBand.ink);
  });

  // A plain wash whose top is a mid grey: white reads 3.95:1 on it, below 4.5 and above 3.
  const grey = Color(0xFF808080);
  ThemeColors washOf(Color top, {List<Color>? band}) => ThemeColors(
        page: top, card: top, row: top, ink: top, inkMuted: top, headerTop: top, headerEnd: top, onHeader: top, onHeaderIdle: top, navBar: top, navOn: top, navOff: top,
        accent: top, onAccent: top, link: top, decor: top, headerBand: band);
  void nameProbe(Color top, {List<Color>? band}) {
    lookRegistry.register(LookRegistration<ThemePalette>(point: themesPalettePoint, look: 'probe', value: ThemePalette(light: washOf(top, band: band), dark: washOf(top, band: band))));
    Look.apply({themesPalettePoint: 'probe'});
  }

  for (final choice in [ThemeChoice.light, ThemeChoice.dark]) {
    test('the real mico theme keeps the white of its band, ${choice.name} (owner 2026-11-24)', () {
      AppThemeMode.setForTest(choice);
      Look.apply({themesPalettePoint: 'mico'});
      expect(inkOnHeader(MicoPalette.onBand), MicoPalette.onBand);
    });
  }

  test('a header that is a file keeps the ink asked, whatever the colour under it', () {
    AppThemeMode.setForTest(ThemeChoice.light);
    ThemeHeaderArts.register('probe', const ThemeHeaderArt('assets/x.json'));
    nameProbe(const Color(0xFFFFFFFF));
    expect(inkOnHeader(MicoPalette.onBand), MicoPalette.onBand);
  });

  test('a named plain wash is read on its headerTop: white on a mid grey (3.95:1) turns dark, white on a dark top stays', () {
    AppThemeMode.setForTest(ThemeChoice.light);
    nameProbe(grey);
    final ink = inkOnHeader(MicoPalette.onBand);
    expect(ColorManager.contrastRatio(MicoPalette.onBand, grey), inInclusiveRange(3.0, 4.4));
    expect(ColorManager.contrastRatio(ink, grey), greaterThanOrEqualTo(4.5));
    lookRegistry.clear();
    nameProbe(const Color(0xFF101030));
    expect(inkOnHeader(MicoPalette.onBand), MicoPalette.onBand);
  });

  test('a strip of colours is the decision of the theme even when its first colour is a mid grey', () {
    AppThemeMode.setForTest(ThemeChoice.light);
    nameProbe(grey, band: const [grey, Color(0xFFFFFFFF)]);
    expect(inkOnHeader(MicoPalette.onBand), MicoPalette.onBand);
  });

  test('no theme named and a light header: the ink turns dark', () {
    AppThemeMode.setForTest(ThemeChoice.light);
    expect(ColorManager.contrastRatio(inkOnHeader(MicoPalette.onBand), (BackgroundImgWidget.bandGradient as LinearGradient).colors.first), greaterThanOrEqualTo(4.5));
  });
}
