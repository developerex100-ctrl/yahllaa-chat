// The ID on the "Me" page can be copied in EVERY look: a tap on the ID line puts what is drawn (the special ID when the user wears one, else the UID) on the clipboard.
// The nuo header and the nuo palette page drew it as a plain Text with no copy (owner item 150).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/public_id.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/base/user_fields.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/me_looks/me_page.dart';
import 'package:general/src/features/profile/me_looks/palette/palette_me_spec.dart';
import 'package:general/src/features/profile/profile_me_looks.dart';
import 'package:general/src/features/profile/uid/uid_places.dart';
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

const List<String> _allLooks = ['classic', profileMeHeaderArt, profileMeGrid, profileMeChips, profileMeMico, profileMeNuo, profileMeSnapy];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() async {
    AppThemeMode.setForTest(null);
    meLookTearDown();
    Places.clear();
    profileMenuEntries.clear();
    await GetIt.instance.reset();
  });

  for (final special in [false, true]) {
    for (final look in _allLooks) {
      testWidgets('$look: a tap on the ID copies ${special ? 'the special ID' : 'the UID'}', (tester) async {
        GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
        registerThemePalettes();
        Places.register(publicIdPlace, userUidEntry);
        if (special) {
          Places.register(publicIdPlace, PlaceEntry(id: 'sp', feature: 'fake', data: {'shown': (UserExtras extras) => '88'}));
        }
        meLookSetUp(look);
        if (look == profileMeNuo || look == profileMeSnapy) {
          AppThemeMode.setForTest(ThemeChoice.light);
          Look.apply({profileMePoint: look, themesPalettePoint: look});
        }
        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
          return null;
        });
        addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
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

        final want = special ? '88' : '1234567';
        final line = find.textContaining(want);
        expect(line, findsWidgets, reason: '$look draws the ID');
        await tester.tap(line.first);
        await tester.pump();
        expect(copied, want, reason: '$look: the tap copies the ID that is drawn');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 25));
      });
    }
  }

  testWidgets('the palette page with the counters under the ID (the nuo palette): a tap on the ID copies it', (tester) async {
    GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
    registerThemePalettes();
    Places.register(publicIdPlace, userUidEntry);
    AppThemeMode.setForTest(ThemeChoice.light);
    Look.apply({themesPalettePoint: 'nuo'});
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) return;
      prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(home: MePage(spec: paletteMeSpec)),
    ));
    await tester.pump();
    expect(find.textContaining('1234567'), findsWidgets);
    await tester.tap(find.textContaining('1234567').first);
    await tester.pump();
    expect(copied, '1234567');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 25));
  });
}
