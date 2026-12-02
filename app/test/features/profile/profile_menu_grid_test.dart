// The profile's menu is two cards of the same look: a grid of tiles (a big icon with the name under it) over a list.
// Every feature that registers a menu entry is a tile with no code in the profile; only an entry that asks for
// `ProfileMenuShape.list` (customer service) stays in the list with settings.

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart' show RequestState, MyDataModel, StringManager, ImageWidget, AppDivider;
import 'package:general/src/features/layout/presentation/menu/list_tile_body.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/customer_service/customer_service_module.dart' show supportMenuEntry;
import 'package:general/src/features/customer_service/customer_service_strings.dart';
import 'package:general/src/features/layout/presentation/menu/menu_grid_card.dart';
import 'package:general/src/features/layout/presentation/menu/third_card_body.dart';
import 'package:general/src/features/levels/levels_module.dart' show levelsMenuEntry;
import 'package:general/src/features/levels/levels_strings.dart';
import 'package:general/src/features/profile/presentation/profile/view/profile_screen.dart';
import 'package:get_it/get_it.dart';

import 'profile_folder_fakes.dart';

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
      userEntity: MyDataModel.fromJson(const {'id': 3, 'name': 'Sara', 'uid': '1234567'}),
    ));
  }
}

ProfileMenuEntry _tile(String id, {int order = 10, void Function(BuildContext)? onTap}) => ProfileMenuEntry(
      id: id,
      order: order,
      titleKey: id,
      iconBuilder: (_) => const Icon(Icons.star),
      onTap: onTap ?? (_) {},
    );

/// An entry the classic profile is asked to draw at [spot] (what the invitation code does in production: before the level row).
ProfileMenuEntry _placed(String id, ProfileMenuSpot spot, {ProfileMenuShape shape = ProfileMenuShape.grid}) => ProfileMenuEntry(
      id: id,
      order: 10,
      titleKey: id,
      iconBuilder: (_) => const Icon(Icons.star),
      onTap: (_) {},
      shape: shape,
      spots: {ProfileMenuSkin('classic'): spot},
    );

void main() {
  tearDown(() async {
    profileMenuEntries.clear();
    await GetIt.instance.reset();
    registerProfileFolderFakes();
  });

  Future<void> pumpPage(WidgetTester tester, {double width = 360}) async {
    GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) return;
      prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    tester.view.physicalSize = Size(width, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: Scaffold(body: ProfilePage())),
    ));
    await tester.pump();
  }

  Finder inGrid(Finder f) => find.descendant(of: find.byType(MenuGridCard), matching: f);
  Finder inList(Finder f) => find.descendant(of: find.byType(ThirdCardBody), matching: f);

  testWidgets('the grid card is above the list card, and both are the same card', (tester) async {
    profileMenuEntries
      ..register(levelsMenuEntry)
      ..register(supportMenuEntry);
    await pumpPage(tester);

    final grid = find.byType(MenuGridCard);
    final list = find.byType(ThirdCardBody);
    expect(grid, findsOneWidget);
    expect(list, findsOneWidget);
    expect(tester.getBottomLeft(grid).dy, lessThan(tester.getTopLeft(list).dy));
    final g = tester.getRect(grid);
    final l = tester.getRect(list);
    expect(g.left, l.left, reason: 'same margins');
    expect(g.width, l.width, reason: 'same width');
    Decoration? cardOf(Finder f) => tester.widget<Container>(find.descendant(of: f, matching: find.byType(Container)).first).decoration;
    expect(cardOf(grid), cardOf(list), reason: 'same edges and background');
  });

  testWidgets('the level is a tile of the grid; customer service and settings are rows of the list', (tester) async {
    profileMenuEntries
      ..register(levelsMenuEntry)
      ..register(supportMenuEntry);
    await pumpPage(tester);

    expect(inGrid(find.text(LevelsStrings.myLevel)), findsOneWidget);
    expect(inList(find.text(LevelsStrings.myLevel)), findsNothing);
    expect(inGrid(find.text(CustomerServiceStrings.helpCenter)), findsNothing);
    expect(inList(find.text(CustomerServiceStrings.helpCenter)), findsOneWidget);
    expect(inList(find.text(StringManager.settings)), findsOneWidget);
  });

  testWidgets('a feature the profile never heard of is a tile with no code in the profile, and tapping it opens it', (tester) async {
    var opened = 0;
    profileMenuEntries
      ..register(_tile('brand_new_feature', onTap: (_) => opened++))
      ..register(_tile('another_new_one', order: 11));
    await pumpPage(tester);

    expect(inGrid(find.text('brand_new_feature')), findsOneWidget);
    expect(inGrid(find.text('another_new_one')), findsOneWidget);
    await tester.tap(find.text('brand_new_feature'));
    expect(opened, 1);
  });

  testWidgets('tiles follow order, wrap after four, and a hidden or unavailable one is not drawn', (tester) async {
    for (var i = 0; i < 5; i++) {
      profileMenuEntries.register(_tile('t$i', order: i));
    }
    profileMenuEntries
      ..register(ProfileMenuEntry(
        id: 'gone',
        order: 7,
        titleKey: 'gone',
        iconBuilder: (_) => const SizedBox(),
        onTap: (_) {},
        spots: const {ProfileMenuSkin('classic'): ProfileMenuSpot.hidden},
      ))
      ..register(ProfileMenuEntry(
        id: 'not_for_him',
        order: 8,
        titleKey: 'not_for_him',
        iconBuilder: (_) => const SizedBox(),
        onTap: (_) {},
        visible: (_) => false,
      ));
    await pumpPage(tester);

    Offset at(String t) => tester.getTopLeft(find.text(t));
    expect(at('t0').dx, lessThan(at('t1').dx));
    expect(at('t3').dx, greaterThan(at('t2').dx));
    expect(at('t4').dy, greaterThan(at('t0').dy), reason: 'the fifth is on a second row');
    expect(at('t4').dx, closeTo(at('t0').dx, 1), reason: 'under the first column');
    expect(find.text('gone'), findsNothing);
    expect(find.text('not_for_him'), findsNothing);
  });

  testWidgets('no feature: no grid card at all', (tester) async {
    await pumpPage(tester);
    expect(find.byType(MenuGridCard), findsNothing);
  });

  testWidgets('one feature: one centered tile, no empty cells', (tester) async {
    profileMenuEntries.register(_tile('only_one'));
    await pumpPage(tester);
    final tile = tester.getRect(find.ancestor(of: find.text('only_one'), matching: find.byType(InkWell)).first);
    final card = tester.getRect(find.byType(MenuGridCard));
    expect(tile.center.dx, closeTo(card.center.dx, 1));
  });

  testWidgets('the icon is a fixed 52 box that contains the picture whatever box its feature drew; the cell is at least 88 high', (tester) async {
    for (var i = 0; i < 4; i++) {
      profileMenuEntries.register(_tile('n$i', order: i));
    }
    profileMenuEntries.register(ProfileMenuEntry(
      id: 'wide_picture',
      order: 9,
      titleKey: 'wide_picture',
      iconBuilder: (_) => const ImageWidget(image: 'lib/src/features/levels/assets/icons/levels.webp', height: 25, width: 34),
      onTap: (_) {},
    ));
    await pumpPage(tester);
    final box = tester.getSize(find.ancestor(of: inGrid(find.byType(Icon)).first, matching: find.byType(FittedBox)).first);
    expect(box.width, closeTo(52 * 360 / 375, 0.5));
    final picture = tester.widget<ImageWidget>(inGrid(find.byType(ImageWidget)));
    expect(picture.boxFit, BoxFit.contain);
    expect(picture.width, picture.height, reason: 'square box, not the 34x25 the feature gave');
    final cell = tester.getSize(find.ancestor(of: find.text('n0'), matching: find.byType(InkWell)).first);
    expect(cell.height, greaterThanOrEqualTo(88 * 1400 / 812 - 1), reason: '88 high on the page scale (.h)');
  });

  testWidgets('the label is 12 and semi-bold, two lines at most', (tester) async {
    profileMenuEntries.register(_tile('a_very_long_name_that_wraps_and_wraps_and_wraps_and_wraps_and_wraps_over_two_lines'));
    await pumpPage(tester);
    final text = tester.widget<Text>(inGrid(find.byType(Text)).first);
    expect(text.style?.fontSize, closeTo(12 * 360 / 375, 0.01), reason: '12 on the page scale (.sp)');
    expect(text.style?.fontWeight, FontWeight.w600);
    expect(text.maxLines, 2);
  });

  testWidgets('four in a row from 340 wide', (tester) async {
    for (var i = 0; i < 4; i++) {
      profileMenuEntries.register(_tile('n$i', order: i));
    }
    await pumpPage(tester, width: 360);
    expect(tester.getTopLeft(find.text('n3')).dy, tester.getTopLeft(find.text('n0')).dy);
  });

  // The edge itself: the rule is "340 or wider", so 340 is four in a row and one dp less is three. 360 and 320 do not tell 330, 340 and 350 apart.
  testWidgets('four in a row at exactly 340 wide', (tester) async {
    for (var i = 0; i < 4; i++) {
      profileMenuEntries.register(_tile('n$i', order: i));
    }
    await pumpPage(tester, width: 340);
    expect(tester.getTopLeft(find.text('n3')).dy, tester.getTopLeft(find.text('n0')).dy);
  });

  testWidgets('three in a row at 339 wide', (tester) async {
    for (var i = 0; i < 4; i++) {
      profileMenuEntries.register(_tile('n$i', order: i));
    }
    await pumpPage(tester, width: 339);
    expect(tester.getTopLeft(find.text('n3')).dy, greaterThan(tester.getTopLeft(find.text('n0')).dy));
    expect(tester.getTopLeft(find.text('n2')).dy, tester.getTopLeft(find.text('n0')).dy);
  });

  testWidgets('three in a row under 340 wide', (tester) async {
    for (var i = 0; i < 4; i++) {
      profileMenuEntries.register(_tile('n$i', order: i));
    }
    await pumpPage(tester, width: 320);
    expect(tester.getTopLeft(find.text('n3')).dy, greaterThan(tester.getTopLeft(find.text('n0')).dy));
    expect(tester.getTopLeft(find.text('n2')).dy, tester.getTopLeft(find.text('n0')).dy);
  });

  testWidgets('the list rows are 56 high with a hairline between them', (tester) async {
    profileMenuEntries.register(supportMenuEntry);
    await pumpPage(tester);
    final rows = find.descendant(of: find.byType(ThirdCardBody), matching: find.byType(ListTileBody));
    expect(rows, findsNWidgets(2));
    const h = 56 * 1400 / 812;
    for (var i = 0; i < 2; i++) {
      expect(tester.getSize(rows.at(i)).height, closeTo(h, 1));
    }
    expect(find.descendant(of: find.byType(ThirdCardBody), matching: find.byType(AppDivider)), findsOneWidget, reason: 'between the two, none after the last');
  });

  // The list card draws the entries placed before the level row and after the charge-agency row, and ONLY the ones that asked to be list rows
  // (`shape: ProfileMenuShape.list` in third_card_body.dart). Without that filter a tile placed there (the invitation code is registered before
  // the level row and is a tile) would be drawn twice: in the grid and again as a row of the list card.
  testWidgets('a tile placed before the level row or after the charge-agency row is drawn once, in the grid, and never again in the list card', (tester) async {
    profileMenuEntries
      ..register(_placed('tile_before_level', const ProfileMenuSpot.before('level')))
      ..register(_placed('tile_after_charge', const ProfileMenuSpot.after('charge_agency')));
    await pumpPage(tester);

    for (final id in ['tile_before_level', 'tile_after_charge']) {
      expect(find.text(id), findsOneWidget, reason: '$id is on the page once');
      expect(inGrid(find.text(id)), findsOneWidget, reason: '$id is a tile of the grid');
      expect(inList(find.text(id)), findsNothing, reason: '$id is not a row of the list card too');
    }
  });

  testWidgets('a row that asked for the list at those two places is drawn in the list card and not as a tile', (tester) async {
    profileMenuEntries
      ..register(_placed('row_before_level', const ProfileMenuSpot.before('level'), shape: ProfileMenuShape.list))
      ..register(_placed('row_after_charge', const ProfileMenuSpot.after('charge_agency'), shape: ProfileMenuShape.list));
    await pumpPage(tester);

    for (final id in ['row_before_level', 'row_after_charge']) {
      expect(find.text(id), findsOneWidget, reason: '$id is on the page once');
      expect(inList(find.text(id)), findsOneWidget, reason: '$id is a row of the list card');
      expect(inGrid(find.text(id)), findsNothing, reason: '$id is not a tile');
    }
  });
}
