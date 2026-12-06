// The Agency Center of an agency owner whose agency has no picture or no bio yet (Dina 11-21 on v71, QA Agency Cairo: no bio, no picture).
// The page asks for them before it shows anything else: the window "Add your agency information" opens by itself once. Its X went to the first
// page of the app (the Agency Center was dropped), and under the window the page was a blank surface, so the owner who came back found an empty
// page with no word and no way to the window. Now the X closes the window only, and the page says what is missing with a button that opens it.
// The agencies module runs as installed, over the fake server of the wallet walks. With WALK_SHOTS=<dir> the page is written as pictures.
import 'dart:async' show unawaited;
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart' show FormData;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show AppEmptyState, MyDataModel, StringManager;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/core/user_data/user_data_repository.dart';
import 'package:general/src/features/agency/agency_module.dart';
import 'package:general/src/features/agency/agency_strings.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/agency_manager_screen/view/agency_manager_screen.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/widgets/add_all_datat_dialog.dart';
import 'package:get_it/get_it.dart';

import '../../support/golden_fonts.dart';
import '../wallet/wallet_walk_harness.dart';

/// Signs in as the owner of agency 14 (`user_types` 2 is an agency owner), or as one of its hosts.
void _signIn({required bool owner}) {
  MyDataModel.getInstance().clearInstance();
  MyDataModel.fromJson({
    'id': 3,
    'name': 'Sara',
    'uid': '1234567',
    'bio': '',
    'profile': const {'joined_at': '2026-01-02'},
    'user_types': owner ? const [1, 2] : const [1],
    'agency': {'id': 14, 'name': 'QA Agency Cairo', 'status': 1, 'image': '', 'member_count': 1},
  });
}

/// `GET agencies/details/14` as the server answers it for an agency with [img] and [bio].
Map<String, Object?> _agency({String img = '', String bio = ''}) => {
  'id': 14,
  'name': 'QA Agency Cairo',
  'img': img,
  'bio': bio,
  'user_agency_status': 1,
  'owner': {'id': 3, 'name': 'Sara', 'uid': '1234567', 'image': ''},
};

void _install() {
  final di = GetIt.instance;
  di.registerLazySingleton<UserDataRepository>(() => UserDataRepositoryImp(dioFactory: di()));
  di.registerLazySingleton(() => FetchMyDataUseCase(repository: di()));
  di.registerLazySingleton(() => FetchUserDataUseCase(repository: di()));
  di.registerLazySingleton(() => FetchUserDataBloc(di(), di()));
  AgencyModule().registerDependencies(di);
}

/// Opens the Agency Center the way the app does: pushed over the page the owner was on, so a close that pops too far is seen.
Future<void> _open(WidgetTester tester, {bool dark = false, bool rtl = false, double ratio = 1}) async {
  await pumpWalk(tester, const Scaffold(body: Text('the profile')), ratio: ratio, dark: dark, rtl: rtl);
  unawaited(walkNav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const AgencyManagerScreen())));
  await settle(tester);
  tester.takeException();
}

/// The server's Arabic for the app, every Modules/*/Resources/i18n/app/ar.json of the checkout named by I18N_SERVER_REPO (null without one).
Map<String, dynamic>? _serverArabic() {
  final root = Platform.environment['I18N_SERVER_REPO'];
  if (root == null || root.isEmpty) return null;
  final words = <String, dynamic>{};
  final modules = Directory('$root/Modules');
  final files = [
    File('$root/database/i18n/app/ar.json'),
    if (modules.existsSync())
      for (final m in modules.listSync().whereType<Directory>()) File('${m.path}/Resources/i18n/app/ar.json'),
  ];
  for (final f in files.where((f) => f.existsSync())) {
    words.addAll(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
  }
  return words;
}

Finder get _window => find.byType(AddAllDataDialog);
Finder get _panel => find.widgetWithText(AppEmptyState, AgencyStrings.agencyInfoMissingTitle);

void main() {
  setUpAll(loadGoldenFonts);
  setUp(() {
    walkSetUp();
    answers['GET /agencies/details/14'] = _agency();
  });
  tearDown(() async {
    MyDataModel.getInstance().clearInstance();
    await walkTearDown();
  });

  testWidgets('no bio and no picture: the window opens by itself, and its X closes the window only, not the Agency Center', (tester) async {
    _signIn(owner: true);
    _install();
    await _open(tester);
    expect(_window, findsOneWidget, reason: 'the window asks for what is missing as the page opens');

    await tester.tap(find.descendant(of: _window, matching: find.byIcon(Icons.close)));
    await settle(tester);
    tester.takeException();

    expect(_window, findsNothing);
    expect(pushed, isEmpty, reason: 'Dina 11-21: the X went to the first page of the app');
    expect(find.byType(AgencyManagerScreen), findsOneWidget, reason: 'the Agency Center stays open under the closed window');
  });

  testWidgets('with the window closed the page says what is missing, and its button opens the window again', (tester) async {
    _signIn(owner: true);
    _install();
    await _open(tester);
    await tester.tap(find.descendant(of: _window, matching: find.byIcon(Icons.close)));
    await settle(tester);
    tester.takeException();

    expect(_panel, findsOneWidget, reason: 'Dina 11-21: the page was a blank surface, even after 12 seconds');
    expect(find.text(AgencyStrings.agencyInfoMissingHint), findsOneWidget);

    await tester.tap(find.descendant(of: _panel, matching: find.text(AgencyStrings.agencyAddInfo)));
    await settle(tester);
    tester.takeException();
    expect(_window, findsOneWidget);
  });

  testWidgets('back in the Agency Center after closing the window: the panel, not a blank page (Dina 11-21, second visit)', (tester) async {
    _signIn(owner: true);
    _install();
    await _open(tester);
    await tester.tap(find.descendant(of: _window, matching: find.byIcon(Icons.close)));
    await settle(tester);
    walkNav.currentState!.pop();
    await settle(tester);
    expect(find.text('the profile'), findsOneWidget);

    unawaited(walkNav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const AgencyManagerScreen())));
    await settle(tester);
    tester.takeException();
    expect(_window, findsNothing, reason: 'the window opens by itself once');
    expect(_panel, findsOneWidget, reason: 'Dina 11-21: the second visit was a blank page');
  });

  testWidgets('after the save the Agency Center fills in place: the panel goes, the page stays (Loay 11-21)', (tester) async {
    answers['GET /agencies/details/14'] = _agency(img: 'https://test.invalid/a.png');
    _signIn(owner: true);
    _install();
    await _open(tester);
    expect(_window, findsOneWidget, reason: 'a picture but no bio');

    // the server takes the bio and answers the agency as it now is; the page asks for it again after the save
    answers['POST /agencies/14'] = _agency(img: 'https://test.invalid/a.png', bio: 'We sing');
    answers['GET /agencies/details/14'] = _agency(img: 'https://test.invalid/a.png', bio: 'We sing');
    await tester.enterText(find.descendant(of: _window, matching: find.byType(TextField)).last, 'We sing');
    await tester.tap(find.descendant(of: _window, matching: find.text(StringManager.save)));
    await settle(tester);
    tester.takeException();

    final saves = sent.where((s) => s.method == 'POST' && s.path == '/agencies/14').toList();
    expect(saves, hasLength(1), reason: 'the save is sent once');
    expect(Map.fromEntries((saves.single.body! as FormData).fields), {'name': 'QA Agency Cairo', 'contents': 'We sing'});
    expect(_window, findsNothing, reason: 'the window closes on the saved answer');
    expect(_panel, findsNothing, reason: 'the agency now has its picture and bio');
    expect(find.byType(FirstTabManagerScreen), findsOneWidget, reason: 'the Agency Center itself, in place');
    expect(pushed, isEmpty, reason: 'no page was left');
  });

  testWidgets('a bio but no picture is still missing information', (tester) async {
    answers['GET /agencies/details/14'] = _agency(bio: 'We sing');
    _signIn(owner: true);
    _install();
    await _open(tester);
    expect(_window, findsOneWidget);
    expect(_panel, findsOneWidget);
  });

  testWidgets('a picture and a bio: no window and no panel', (tester) async {
    answers['GET /agencies/details/14'] = _agency(img: 'https://test.invalid/a.png', bio: 'We sing');
    _signIn(owner: true);
    _install();
    await _open(tester);
    expect(_window, findsNothing);
    expect(_panel, findsNothing);
    expect(find.byType(FirstTabManagerScreen), findsOneWidget, reason: 'the Agency Center itself, not a failed page');
  });

  testWidgets('a host of the agency is never asked for its information', (tester) async {
    _signIn(owner: false);
    _install();
    await _open(tester);
    expect(_window, findsNothing);
    expect(_panel, findsNothing);
    expect(find.byType(FirstTabManagerScreen), findsOneWidget, reason: 'the Agency Center itself, not a failed page');
  });
  testWidgets('the panel and the window as the phone draws them, light and dark, English and Arabic (with WALK_SHOTS)', (tester) async {
    if ((Platform.environment['WALK_SHOTS'] ?? '').isEmpty) return;
    walkArabic = _serverArabic();
    addTearDown(() => walkArabic = null);
    for (final rtl in [false, if (walkArabic != null) true]) {
      for (final dark in [false, true]) {
        // a fresh app each time: the window opens by itself only on the first load of the agency
        await walkTearDown();
        walkSetUp();
        answers['GET /agencies/details/14'] = _agency();
        _signIn(owner: true);
        _install();
        final name = '${dark ? 'dark' : 'light'}_${rtl ? 'ar' : 'en'}';
        await withPhoneShadows(() async {
          await _open(tester, dark: dark, rtl: rtl, ratio: walkRatio);
          await shot(tester, 'agency_center_window_$name');
          await tester.tap(find.descendant(of: _window, matching: find.byIcon(Icons.close)));
          await settle(tester);
          await shot(tester, 'agency_center_missing_$name');
        });
        tester.takeException();
      }
    }
  });
}
