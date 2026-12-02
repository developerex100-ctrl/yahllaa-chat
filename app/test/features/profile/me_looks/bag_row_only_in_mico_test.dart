// The bag's row (the mall registers it for the profile menu) is the mico look's tile only: the chips, grid and gift-palette looks do not draw it, though
// each reads the registry its own way (the chips look asks for the bag by id, the palette look lists every row). Run with the mall module really registered.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart' show Hive, KeysManager, MyDataModel, RequestState;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/mall/mall_module.dart';
import 'package:general/src/features/mall/mall_strings.dart';
import 'package:general/src/features/profile/me_looks/chips/chips_spec.dart';
import 'package:general/src/features/profile/me_looks/grid/grid_spec.dart';
import 'package:general/src/features/profile/me_looks/me_page.dart';
import 'package:general/src/features/profile/me_looks/mico/mico_spec.dart';
import 'package:general/src/features/profile/me_looks/palette/palette_me_spec.dart';
import 'package:general/src/features/profile/me_looks/palette/snapy_me_spec.dart';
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
      userEntity: MyDataModel.fromJson(const {'id': 3, 'name': 'Sara Ahmed', 'uid': '1234567'}),
    ));
  }
}

Future<void> _pump(WidgetTester tester, MePageSpec spec) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(390, 844),
    builder: (_, __) => MaterialApp(home: MePage(spec: spec)),
  ));
  await tester.pump();
}

void main() {
  late Directory tmp;
  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('bag_row_only_in_mico');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });
  tearDownAll(() async => Hive.close());

  setUp(() {
    GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
    registerThemePalettes();
    profileMenuEntries.clear();
    MallModule().registerDependencies(GetIt.instance);
  });

  tearDown(() async {
    Look.reset();
    lookRegistry.clear();
    Places.clear();
    profileMenuEntries.clear();
    await GetIt.instance.reset();
  });

  testWidgets('the registry holds the bag row (the mall registered it) and the mico look draws it as a tile', (tester) async {
    expect(profileMenuEntries.visible().map((e) => e.id), contains('bag'));
    await _pump(tester, micoMeSpec);
    expect(find.text(MallStrings.myBag), findsOneWidget);
  });

  testWidgets('the chips look draws no bag tile', (tester) async {
    await _pump(tester, chipsMeSpec);
    expect(find.text(MallStrings.myBag), findsNothing);
  });

  testWidgets('the grid look draws no bag row', (tester) async {
    await _pump(tester, gridMeSpec);
    expect(find.text(MallStrings.myBag), findsNothing);
  });

  for (final id in ['nuo', 'snapy']) {
    testWidgets('the $id palette look lists no bag row', (tester) async {
      Look.apply({themesPalettePoint: id});
      await _pump(tester, paletteMeSpec);
      expect(find.byKey(const ValueKey('palette_me_row_bag')), findsNothing);
      expect(find.byKey(const ValueKey('palette_me_row_mall')), findsOneWidget, reason: 'the store row is still listed: the page is not empty for another reason');
    });
  }

  testWidgets('the snapy page lists no bag in its services and still lists the store', (tester) async {
    Look.apply({themesPalettePoint: 'snapy'});
    await _pump(tester, snapyMeSpec);
    expect(find.byKey(const ValueKey('snapy_me_row_bag')), findsNothing);
    expect(find.byKey(const ValueKey('snapy_me_row_mall')), findsOneWidget, reason: 'the store is still there: the grid is not empty for another reason');
  });
}
