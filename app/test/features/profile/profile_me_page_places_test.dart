// With the profile installed, its page is the "me" page (menu.page) and it draws the three fixed places of the base page:
// a row, a header action and a header piece that another feature registered show in it as they do in the plain page. When the
// profile is closed the plain page is back.

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/menu_places.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/profile_header_action.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart' show RequestState, MyDataModel;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/layout/presentation/menu/menu_page.dart';
import 'package:general/src/features/profile/profile_module.dart';
import 'package:general/src/features/profile/presentation/profile/view/profile_screen.dart';
import 'package:general/src/features/ui_theme/theme_screens.dart';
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
    emit(
      state.copyWith(
        reqState: RequestState.loaded,
        userEntity: MyDataModel.fromJson(const {
          'id': 3,
          'name': 'Sara',
          'uid': '1234567',
        }),
      ),
    );
  }
}

void _fillPlaces() {
  Places.register(
    menuHeaderPlace,
    PlaceEntry(
      id: 'h',
      feature: 'fake',
      data: {
        'builder':
            ((BuildContext c, Map<String, Object?> a) =>
                    const Text('FAKE_HEADER'))
                as PlaceWidgetBuilder,
      },
    ),
  );
  profileMenuEntries.register(
    ProfileMenuEntry(
      id: 'fake_row',
      order: 1,
      feature: 'fake',
      titleKey: 'FAKE_ROW',
      iconBuilder: (_) => const SizedBox(),
      onTap: (_) {},
    ),
  );
  profileHeaderActions.register(
    ProfileHeaderAction(
      id: 'fake_action',
      order: 1,
      feature: 'fake',
      builder: (_) => const Text('FAKE_ACTION'),
    ),
  );
}

void main() {
  setUp(() => ProfileModule().registerDependencies(GetIt.instance));
  tearDown(() async {
    AppFeatures.applyFromJson(null);
    Places.clear();
    profileMenuEntries.clear();
    profileHeaderActions.clear();
    await GetIt.instance.reset();
  });

  Future<void> pump(WidgetTester tester) async {
    GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) return;
      prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: buildProfileScreen()),
      ),
    );
    await tester.pump();
  }

  testWidgets(
    'the profile fills menu.page: its page is drawn, not the plain one',
    (tester) async {
      expect(Places.entries(menuPagePlace).map((e) => e.feature), ['profile']);
      expect(Places.entries(userEditPlace).map((e) => e.feature), ['profile']);
      await pump(tester);
      expect(find.byType(ProfilePage), findsOneWidget);
      expect(find.byType(MenuPage), findsNothing);
    },
  );

  testWidgets(
    'a row, an action and a header piece of another feature show in the profile page',
    (tester) async {
      _fillPlaces();
      await pump(tester);
      expect(find.byType(ProfilePage), findsOneWidget);
      expect(find.text('FAKE_HEADER'), findsOneWidget);
      expect(find.text('FAKE_ROW'), findsOneWidget);
      expect(find.text('FAKE_ACTION'), findsOneWidget);
    },
  );

  testWidgets(
    'when the profile is closed the plain page is back, with the same places',
    (tester) async {
      _fillPlaces();
      AppFeatures.applyFromJson({
        'profile': {'enabled': false},
      });
      await pump(tester);
      expect(find.byType(ProfilePage), findsNothing);
      expect(find.byType(MenuPage), findsOneWidget);
      expect(find.text('FAKE_HEADER'), findsOneWidget);
      expect(find.text('FAKE_ROW'), findsOneWidget);
      expect(find.text('FAKE_ACTION'), findsOneWidget);
    },
  );
}
