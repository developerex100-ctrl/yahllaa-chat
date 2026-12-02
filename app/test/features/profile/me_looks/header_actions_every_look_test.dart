// The small controls a feature puts next to the user's name (`profileHeaderActions`: the account-switch arrow, the bell, the lucky box) show in EVERY look of the "Me" tab, beside
// the name. A look that forgets the slot makes the feature's control disappear from the page of that theme (account switching was missing from mico, nuo and V-One).
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/profile_header_action.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/profile_me_looks.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:get_it/get_it.dart';

import 'me_look_subject.dart';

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

/// Every look the profile declares (the classic page is the default, the rest are registered); the two gift themes also need their palette.
const List<String> _allLooks = ['classic', profileMeHeaderArt, profileMeGrid, profileMeChips, profileMeMico, profileMeNuo, profileMeSnapy];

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

  for (final look in _allLooks) {
    testWidgets('$look: a registered header action is drawn beside the name', (tester) async {
      GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
      registerThemePalettes();
      profileHeaderActions.register(ProfileHeaderAction(id: 'fake', order: 1, builder: (_) => const SizedBox(key: ValueKey('fake_header_action'), width: 24, height: 24)));
      meLookSetUp(look);
      if (look == profileMeNuo || look == profileMeSnapy) {
        AppThemeMode.setForTest(ThemeChoice.light);
        Look.apply({profileMePoint: look, themesPalettePoint: look});
      }
      tester.view.physicalSize = const Size(390 * 2, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final prev = FlutterError.onError;
      FlutterError.onError = (d) {
        if (d.exceptionAsString().contains('overflowed')) return;
        prev?.call(d);
      };
      addTearDown(() => FlutterError.onError = prev);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: meLookPage(look)),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();

      expect(find.byKey(const ValueKey('fake_header_action')), findsOneWidget, reason: '$look draws the header actions');
      final action = tester.getRect(find.byKey(const ValueKey('fake_header_action')));
      final name = tester.getRect(find.text('Sara Ahmed').first);
      expect((action.center.dy - name.center.dy).abs(), lessThan(name.height), reason: '$look: the action is on the line of the name');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
