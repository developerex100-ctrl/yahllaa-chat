import 'profile_folder_fakes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/presentation/profile/view/profile_screen.dart';
import 'package:general/src/features/layout/presentation/menu/menu_grid_card.dart';
import 'package:general/src/core/index.dart' show RequestState, MyDataModel, ConstantsManager;
import 'package:get_it/get_it.dart';

class _A implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _B implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _LoadedBloc extends FetchUserDataBloc {
  _LoadedBloc() : super(_A(), _B()) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(
        reqState: RequestState.loaded, userEntity: MyDataModel.getInstance()));
  }
}

const _fakeIds = ['fake_row_a', 'fake_row_b', 'fake_row_c'];

void _registerFakeRows() {
  for (var i = 0; i < _fakeIds.length; i++) {
    profileMenuEntries.register(ProfileMenuEntry(
      id: _fakeIds[i],
      order: i,
      titleKey: 'Fake ${_fakeIds[i]}',
      iconBuilder: (_) => const Icon(Icons.star),
      onTap: (_) {},
    ));
  }
}

void main() {
  tearDown(() async {
    profileMenuEntries.clear();
    homeShownHooks.clear();
    AppFeatures.reset();
    await GetIt.instance.reset();
    registerProfileFolderFakes();
  });

  testWidgets('MenuGridCard draws the tiles features registered (fake entries; the real modules are in test/features/achievement)',
      (tester) async {
    final bloc = FetchUserDataBloc(_A(), _B());
    GetIt.instance.registerSingleton<FetchUserDataBloc>(bloc);
    _registerFakeRows();
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: MenuGridCard())),
      ),
    ));
    await tester.pump();
    for (final id in _fakeIds) {
      final e = profileMenuEntries.visible().firstWhere((e) => e.id == id);
      expect(find.text(e.titleKey), findsOneWidget, reason: id);
    }
  });

  testWidgets('the profile page grid draws the rows features registered (fake entries; the real modules are in test/features/achievement)',
      (tester) async {
    GetIt.instance.registerSingleton<FetchUserDataBloc>(_LoadedBloc());
    _registerFakeRows();
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) return;
      prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: ProfilePage()),
    ));
    await tester.pump();
    for (final id in _fakeIds) {
      final e = profileMenuEntries.visible().firstWhere((e) => e.id == id);
      // naqi draws the grid body only; ThirdCardBody is the other body's.
      expect(find.text(e.titleKey), findsOneWidget, reason: id);
    }
  });
}
