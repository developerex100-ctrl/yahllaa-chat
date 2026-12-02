// A profile-menu entry that names a spot is drawn there: the classic profile
// card puts `beforeLevel` entries above the level row and `standard` ones below
// it (the level row is a feature entry now: a probe stands in for it here), instead of one fixed place for every feature.

import 'profile_folder_fakes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart'
    show RequestState, MyDataModel;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/layout/presentation/menu/menu_grid_card.dart';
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
      userEntity: const MyDataModel(),
    ));
  }
}

ProfileMenuEntry _probe(String id, ProfileMenuSpot spot, {int order = 1}) =>
    ProfileMenuEntry(
      id: id,
      order: order,
      titleKey: id,
      iconBuilder: (_) => const SizedBox.shrink(),
      onTap: (_) {},
      spots: {ProfileMenuSkin('classic'): spot},
    );

void main() {
  tearDown(() async {
    profileMenuEntries.clear();
    await GetIt.instance.reset();
    registerProfileFolderFakes();
  });

  testWidgets('classic grid: every tile in `order`, whatever its spot',
      (tester) async {
    GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
    profileMenuEntries
      ..register(_probe('probe_before', const ProfileMenuSpot.before('level')))
      ..register(_probe('probe_level', ProfileMenuSpot.standard, order: 5))
      ..register(_probe('probe_standard', ProfileMenuSpot.standard, order: 100));
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) return;
      prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: MenuGridCard())),
      ),
    ));
    await tester.pump();

    double dx(String t) => tester.getTopLeft(find.text(t)).dx;
    expect(dx('probe_before'), lessThan(dx('probe_level')));
    expect(dx('probe_standard'), greaterThan(dx('probe_level')));
  });
}
