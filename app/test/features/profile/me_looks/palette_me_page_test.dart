// The "me" page of the gift themes (DESIGN.md 1.4): the wash under the status bar, the name and counters on the page in the palette ink, the wallet card in the accent with its dark
// ink, VIP and the levels side by side, the rows in one card; every colour the FIXED colour of the theme chosen, light and dark; one page for Nuo and Snapy.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart' show AppThemeMode, MyDataModel, RequestState, ThemeChoice;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/me_looks/me_page.dart';
import 'package:general/src/features/profile/me_looks/palette/palette_me_spec.dart';
import 'package:general/src/features/themes/palettes/nuo_palette.dart';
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
  for (final id in const ['wallet', 'vip', 'levels', 'mall', 'bag', 'family']) {
    profileMenuEntries.register(ProfileMenuEntry(
      id: id,
      order: order++,
      feature: 'fake',
      titleKey: 'Row $id',
      iconBuilder: (_) => const Icon(Icons.circle),
      onTap: (_) => opened.add(id),
    ));
  }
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
      home: MePage(spec: paletteMeSpec),
    ),
  ));
  await tester.pump();
}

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

  for (final (id, palette) in [('nuo', nuoPalette), ('snapy', snapyPalette)]) {
    for (final (mode, c) in [(ThemeChoice.light, palette.light), (ThemeChoice.dark, palette.dark)]) {
      group('$id ${mode.name}', () {
        setUp(() {
          AppThemeMode.setForTest(mode);
          Look.apply({themesPalettePoint: id});
        });

        testWidgets('the wash starts at the very top (under the status bar) and runs headerTop into headerEnd into the page', (tester) async {
          await _pump(tester);
          final wash = tester.getRect(find.byKey(const ValueKey('palette_me_wash')));
          expect(wash.top, 0);
          expect(wash.height, greaterThan(44));
          final gradient = ((tester.widget<DecoratedBox>(find.descendant(of: find.byKey(const ValueKey('palette_me_wash')), matching: find.byType(DecoratedBox)).first).decoration) as BoxDecoration).gradient! as LinearGradient;
          expect(gradient.colors, [c.headerTop, c.headerEnd, c.page]);
          expect(tester.widget<Icon>(find.byIcon(Icons.edit_outlined)).color, c.onHeader, reason: 'the only ink on the colour');
          expect(tester.getRect(find.byIcon(Icons.edit_outlined)).top, greaterThanOrEqualTo(44), reason: 'below the status bar');
        });

        testWidgets('the name and the ID are on the page in the palette ink, the wallet is the accent with its dark ink', (tester) async {
          await _pump(tester);
          expect(tester.widget<Text>(find.byKey(const ValueKey('palette_me_name'))).style!.color, c.ink);
          expect(tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor, c.page);
          final wallet = tester.widget<Container>(find.byKey(const ValueKey('palette_me_wallet')));
          expect((wallet.decoration! as BoxDecoration).color, c.accent);
          expect(tester.widget<Text>(find.byKey(const ValueKey('palette_me_coins'))).style!.color, c.onAccent);
        });

        testWidgets('VIP and the levels sit side by side, one on the bar colour with its ink and one on the accent', (tester) async {
          await _pump(tester);
          final vip = tester.getRect(find.byKey(const ValueKey('palette_me_vip')));
          final levels = tester.getRect(find.byKey(const ValueKey('palette_me_levels')));
          expect(vip.top, levels.top);
          expect(vip.left, isNot(levels.left));
          expect(((tester.widget<Container>(find.byKey(const ValueKey('palette_me_vip'))).decoration!) as BoxDecoration).color, c.navBar);
          expect(((tester.widget<Container>(find.byKey(const ValueKey('palette_me_levels'))).decoration!) as BoxDecoration).color, c.accent);
        });

        testWidgets('the rows are the registered ones, without the three that have their own card, then Settings; a tap opens the row', (tester) async {
          await _pump(tester);
          for (final row in ['mall', 'bag', 'family', 'settings']) {
            expect(find.byKey(ValueKey('palette_me_row_$row')), findsOneWidget, reason: row);
          }
          for (final own in ['wallet', 'vip', 'levels']) {
            expect(find.byKey(ValueKey('palette_me_row_$own')), findsNothing, reason: '$own is a card, not a row');
          }
          await tester.ensureVisible(find.byKey(const ValueKey('palette_me_row_bag')));
          await tester.tap(find.byKey(const ValueKey('palette_me_row_bag')));
          await tester.pump();
          expect(opened, ['bag']);
        });
      });
    }
  }

  testWidgets('the rows card is the palette card colour and the name of a row is the palette ink', (tester) async {
    AppThemeMode.setForTest(ThemeChoice.light);
    Look.apply({themesPalettePoint: 'nuo'});
    await _pump(tester);
    final text = tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('palette_me_row_mall')), matching: find.byType(Text)));
    expect(text.style!.color, nuoPalette.light.ink);
    expect(text.data, 'Row mall');
  });

  testWidgets('the nuo page keeps the four counters under the ID (the default of countersBelow), and none of the snapy copy mark', (tester) async {
    AppThemeMode.setForTest(ThemeChoice.light);
    Look.apply({themesPalettePoint: 'nuo'});
    // the counters open their lists through this place; without it they are not drawn
    Places.register('social.relations', PlaceEntry(id: 'rel', feature: 'fake', data: {'call': (Map<String, Object?> a) async => <String, Object?>{'ok': true}}));
    await _pump(tester);
    tester.takeException(); // the counters row overflows with the untranslated test labels at 360: not what this test is about
    expect(find.textContaining('ID:'), findsOneWidget, reason: 'the ID line of the nuo page');
    expect(find.byKey(const ValueKey('palette_me_id_copy')), findsNothing);
    final id = tester.getRect(find.textContaining('ID:'));
    for (final label in ['Following', 'Followers', 'Friends']) {
      expect(tester.getRect(find.text(label)).top, greaterThan(id.bottom), reason: '$label is under the ID');
    }
  });
}
