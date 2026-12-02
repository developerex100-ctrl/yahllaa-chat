// The app's own "me" page, with no feature installed: the name, the ID, the notifications bell, and the
// rows every app has (settings, customer service). A feature that fills the `menu.page` place replaces it.

import 'package:general/src/core/base/public_id.dart';
import 'package:flutter/material.dart';
import 'package:general/src/features/profile/uid/uid_places.dart';
import 'package:get_it/get_it.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/profile_header_action.dart';
import 'package:general/src/features/layout/presentation/menu/notifications_bell.dart';
import 'package:general/src/core/index.dart' show RequestState, MyDataModel;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/layout/presentation/menu/menu_page.dart';
import 'package:general/src/features/ui_theme/theme_screens.dart';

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

void main() {
  Places.register(publicIdPlace, userUidEntry);
  tearDown(() async {
    Places.clear();
    profileHeaderActions.clear();
    await GetIt.instance.reset();
  });

  Future<void> pump(WidgetTester tester, Widget page) async {
    profileHeaderActions.register(notificationsBellAction);
    GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) return;
      prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: page),
    ));
    await tester.pump();
  }

  testWidgets('the plain me page shows the name, the bell (no ID, no edit icon) and the settings row',
      (tester) async {
    await pump(tester, const MenuPage());
    expect(find.text('Sara'), findsOneWidget);
    expect(find.byKey(const ValueKey('me_notifications_bell')), findsOneWidget);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    expect(find.byKey(const ValueKey('me_id')), findsNothing);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('with no feature in the menu.page place the tab draws the plain page', (tester) async {
    await pump(tester, buildProfileScreen());
    expect(find.byType(MenuPage), findsOneWidget);
  });
}
