import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/data/profile_remotely_data_source/profile_remotely_data_source.dart';
import 'package:general/src/features/profile/data/profile_repository_imp/profile_repository_imp.dart';
import 'package:general/src/features/profile/domain/profile_use_case/add_info_uc.dart';
import 'package:general/src/features/profile/domain/profile_use_case/replace_cover_image_uc.dart';
import 'package:general/src/features/profile/presentation/profile/view/page/edit_info_screen/bloc/edit_information/edit_information_bloc.dart';
import 'package:general/src/features/profile/presentation/profile/view/page/edit_info_screen/edit_profile_screen.dart';
import 'package:general/src/features/profile/presentation/profile/view/profile_screen.dart';

import 'profile_folder_fakes.dart';
import 'profile_walk_harness.dart';

/// Not a regression test: a SCREENSHOT TOOL. Does nothing unless PROFILE_SHOTS_DIR and PROFILE_ROLES_JSON (one identity's
/// `{light:{roles}, dark:{roles}}`) are set. It draws the profile page and the edit page, light and dark, with that identity's roles.
class _NoMy implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _NoUser implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _NoCover implements ReplaceCoverImageUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Dio implements DioFactory {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Fetch extends FetchUserDataBloc {
  _Fetch() : super(_NoMy(), _NoUser());
}

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

Future<void> _shot(WidgetTester tester, String file) async {
  await tester.runAsync(() async {
    final view = tester.binding.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    final img = await layer.toImage(view.paintBounds, pixelRatio: 1);
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
    File(file).writeAsBytesSync(bytes.buffer.asUint8List());
  });
}

void main() {
  final out = Platform.environment['PROFILE_SHOTS_DIR'];
  final rolesFile = Platform.environment['PROFILE_ROLES_JSON'];
  final name = Platform.environment['PROFILE_SHOTS_NAME'] ?? 'red';
  final enabled = out != null && out.isNotEmpty && rolesFile != null;

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
  });

  // the test config re-installs the bundled colours in every test's setUp, so the identity goes in inside the test
  void installIdentity() {
    final roles = jsonDecode(File(rolesFile!).readAsStringSync()) as Map<String, dynamic>;
    PanelColors.install({'version': name, 'light': roles['light'], 'dark': roles['dark']});
  }

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('${name}_${look}_profile', (tester) async {
      if (!enabled) return;
      installIdentity();
      walkSetUp();
      await pumpWalk(tester, const ProfilePage(), dark: dark, me: myFull);
      await _shot(tester, '$out/${name}_${look}_profile.png');
      await walkTearDown();
    });

    testWidgets('${name}_${look}_edit_profile', (tester) async {
      if (!enabled) return;
      installIdentity();
      await GetIt.instance.reset();
      registerProfileFolderFakes();
      GetIt.instance.registerSingleton<FetchUserDataBloc>(_Fetch());
      GetIt.instance.registerSingleton<EditInformationBloc>(EditInformationBloc(
        addInfoUc: ProfileAddInfoUc(ProfileRepositoryImp(remotelyDataSource: ProfileRemotelyDataSource(dioFactory: _Dio()))),
        replaceCoverImageUseCase: _NoCover(),
      ));
      MyDataModel.fromJson(const {
        'id': 7,
        'name': 'Sara',
        'bio': 'hello there',
        'profile': {'birthday': '1995-05-05', 'gender': 2},
        'country': {'id': 1, 'iso': 'EG', 'e_name': 'Egypt'},
        'multi_images': [
          {'id': 1, 'img': 'profile/a.jpg'},
          {'id': 2, 'img': 'profile/b.jpg'},
        ],
      });
      AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
      ConstantsManager.colorsNotifier.value++;
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => AppLook(
          builder: (context, l) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: l.theme,
            darkTheme: l.theme,
            themeMode: l.themeMode,
            home: EditProfileScreen(data: MyDataModel.getInstance()),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));
      await _shot(tester, '$out/${name}_${look}_edit_profile.png');
      AppThemeMode.setForTest(null);
      await GetIt.instance.reset();
    });
  }
}
