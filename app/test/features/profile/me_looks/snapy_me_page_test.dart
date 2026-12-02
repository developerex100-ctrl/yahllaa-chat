// The "me" page of Snapy (DESIGN.md 2.4, the reference app V-One): a visitors strip over a card of three counters, two balance cards side by side (coins, diamonds), the VIP strip over
// the services in four columns; every colour the FIXED colour of the Snapy palette, light and dark. Nuo keeps its own page (palette_me_page_test).
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart' show AppThemeMode, ColorManager, MyDataModel, RequestState, ThemeChoice;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/me_looks/me_page.dart';
import 'package:general/src/features/profile/me_looks/palette/snapy_me_spec.dart';
import 'package:general/src/features/profile/profile_me_looks.dart';
import 'package:general/src/features/themes/palettes/snapy_palette.dart';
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

void _rows(List<String> opened) {
  var order = 1;
  for (final id in const ['wallet', 'vip', 'levels', 'mall', 'daily_prize', 'bag', 'family']) {
    profileMenuEntries.register(ProfileMenuEntry(
      id: id,
      order: order++,
      feature: 'fake',
      titleKey: 'Row $id',
      iconBuilder: (_) => const Icon(Icons.circle),
      onTap: (_) => opened.add(id),
    ));
  }
  // the counters open their lists through this place; without it the card is not drawn
  Places.register('social.relations', PlaceEntry(id: 'rel', feature: 'fake', data: {'call': (Map<String, Object?> a) async { opened.add('rel:${a['tab']}'); return <String, Object?>{'ok': true}; }}));
}

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(390, 844),
    builder: (_, __) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(padding: const EdgeInsets.only(top: 44), viewPadding: const EdgeInsets.only(top: 44)),
        child: child!,
      ),
      home: MePage(spec: snapyMeSpec),
    ),
  ));
  await tester.pump();
}

Color _fill(WidgetTester tester, String key) => ((tester.widget<Container>(find.byKey(ValueKey(key))).decoration!) as BoxDecoration).color!;

void main() {
  late List<String> opened;

  setUp(() {
    opened = [];
    GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
    registerThemePalettes();
    _rows(opened);
  });

  tearDown(() async {
    AppThemeMode.setForTest(null);
    Look.reset();
    lookRegistry.clear();
    Places.clear();
    profileMenuEntries.clear();
    await GetIt.instance.reset();
  });

  for (final (mode, c) in [(ThemeChoice.light, snapyPalette.light), (ThemeChoice.dark, snapyPalette.dark)]) {
    group('snapy ${mode.name}', () {
      setUp(() {
        AppThemeMode.setForTest(mode);
        Look.apply({themesPalettePoint: 'snapy'});
      });

      testWidgets('the page is the palette page, the wash starts under the status bar, the ID has its copy mark and the counters are not under it', (tester) async {
        await _pump(tester);
        expect(tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor, c.page);
        expect(tester.getRect(find.byKey(const ValueKey('palette_me_wash'))).top, 0);
        expect(find.byKey(const ValueKey('palette_me_id_copy')), findsOneWidget);
        expect(find.descendant(of: find.byKey(const ValueKey('palette_me_id_copy')), matching: find.byIcon(Icons.copy_rounded)), findsOneWidget);
        expect(find.textContaining('ID:'), findsNothing, reason: 'the ID line of the other page');
      });

      testWidgets('the visitors strip sits on the card of the three counters, each opens its list', (tester) async {
        await _pump(tester);
        final strip = tester.getRect(find.byKey(const ValueKey('snapy_me_visitors')));
        expect(strip.height, closeTo(36.h, 1));
        for (final label in ['Following', 'Followers', 'Friends']) {
          expect(tester.getRect(find.text(label)).top, greaterThan(strip.bottom), reason: '$label is below the strip');
        }
        await tester.tap(find.text('Followers'));
        await tester.tap(find.byKey(const ValueKey('snapy_me_visitors')));
        await tester.pump();
        expect(opened, ['rel:followers', 'rel:visitors']);
      });

      testWidgets('two balance cards side by side: coins on the header colour, diamonds on the rose; the ink reads 4.5:1 on both', (tester) async {
        await _pump(tester);
        final coins = tester.getRect(find.byKey(const ValueKey('snapy_me_coins')));
        final diamonds = tester.getRect(find.byKey(const ValueKey('snapy_me_diamonds')));
        expect(coins.top, diamonds.top);
        expect(coins.left, isNot(diamonds.left));
        expect(_fill(tester, 'snapy_me_coins'), c.headerTop);
        expect(ColorManager.contrastRatio(c.onHeader, _fill(tester, 'snapy_me_coins')), greaterThanOrEqualTo(4.5));
        expect(ColorManager.contrastRatio(c.ink, _fill(tester, 'snapy_me_diamonds')), greaterThanOrEqualTo(4.5));
        expect(ColorManager.contrastRatio(c.link, c.card), greaterThanOrEqualTo(4.5), reason: 'the pill word on its white');
        expect(find.text('Recharge'), findsOneWidget);
        expect(find.text('Withdraw'), findsNothing, reason: 'withdrawing is in the agencies, not on the wallet card');
      });

      testWidgets('a tap on the picture opens the own public profile through the user.open place, as a visitor sees it', (tester) async {
        final calls = <Map<String, Object?>>[];
        Places.register('user.open', PlaceEntry(id: 'u', feature: 'fake', data: {'call': (Map<String, Object?> a) async { calls.add(a); return <String, Object?>{'ok': true}; }}));
        await _pump(tester);
        await tester.tap(find.byKey(const ValueKey('palette_me_avatar')));
        await tester.pump();
        expect(calls, hasLength(1));
        expect(calls.single['user'], isNotNull, reason: 'the user is handed over');
      });

      testWidgets('the wallet cards grow with the text: no overflow at a large text size, and the two stay the same height', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _pump(tester);
        expect(tester.takeException(), isNull, reason: 'a red overflow stripe on the wallet cards');
        final coins = tester.getRect(find.byKey(const ValueKey('snapy_me_coins')));
        final diamonds = tester.getRect(find.byKey(const ValueKey('snapy_me_diamonds')));
        expect(coins.height, closeTo(diamonds.height, 0.5));
        expect(coins.height, greaterThanOrEqualTo(72.h));
      });

      testWidgets('the VIP bar is the original: crown on a hexagon, the invitation line, and the slanted strip "View" at the end', (tester) async {
        await _pump(tester);
        final bar = tester.getRect(find.byKey(const ValueKey('snapy_me_vip')));
        final hex = tester.getRect(find.byKey(const ValueKey('snapy_me_vip_hex')));
        final strip = tester.getRect(find.byKey(const ValueKey('snapy_me_vip_strip')));
        expect(find.text('Get VIP and enjoy the privileges'), findsOneWidget);
        expect(find.textContaining('View'), findsOneWidget);
        expect(find.descendant(of: find.byKey(const ValueKey('snapy_me_vip_hex')), matching: find.byType(ClipPath)), findsOneWidget);
        expect(find.descendant(of: find.byKey(const ValueKey('snapy_me_vip_strip')), matching: find.byType(ClipPath)), findsOneWidget);
        expect(hex.left, lessThan(strip.left), reason: 'the crown at the start, the strip at the end');
        expect(strip.right, closeTo(bar.right, 1));
        expect(strip.height, closeTo(bar.height, 1));
      });

      testWidgets('the services are four to a row; the VIP row is the strip and a tile; no wallet tile; a tap opens the row', (tester) async {
        await _pump(tester);
        expect(find.byKey(const ValueKey('snapy_me_vip')), findsOneWidget);
        expect(find.byKey(const ValueKey('snapy_me_row_wallet')), findsNothing);
        final tops = {for (final id in ['vip', 'levels', 'mall', 'daily_prize', 'bag', 'family']) id: tester.getRect(find.byKey(ValueKey('snapy_me_row_$id'))).top};
        expect({tops['vip'], tops['levels'], tops['mall'], tops['daily_prize']}.length, 1, reason: 'the first four share a row');
        expect(tops['bag'], greaterThan(tops['vip']!), reason: 'the fifth starts the next row');
        expect(find.byKey(const ValueKey('snapy_me_row_settings')), findsOneWidget);
        await tester.ensureVisible(find.byKey(const ValueKey('snapy_me_row_bag')));
        await tester.tap(find.byKey(const ValueKey('snapy_me_row_bag')));
        await tester.pump();
        expect(opened, ['bag']);
      });
    });
  }

  testWidgets('the look `snapy` of `profile.me` draws this page and `nuo` the other one', (tester) async {
    AppThemeMode.setForTest(ThemeChoice.light);
    registerProfileMeLooks();
    Future<void> show(String id) async {
      Look.apply({themesPalettePoint: id, profileMePoint: id});
      tester.view.physicalSize = const Size(430, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ScreenUtilInit(designSize: const Size(390, 844), builder: (_, __) => const MaterialApp(home: ProfileMeLooked(classic: SizedBox()))));
      await tester.pump();
      tester.takeException(); // the counters row of the nuo page overflows with the untranslated test labels: not what this test is about
    }

    await show('snapy');
    expect(find.byKey(const ValueKey('snapy_me_visitors')), findsOneWidget);
    await show('nuo');
    expect(find.byKey(const ValueKey('snapy_me_visitors')), findsNothing);
    expect(find.byKey(const ValueKey('nuo_me_wallet')), findsOneWidget);
  });
}
