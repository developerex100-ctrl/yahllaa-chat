import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/profile_strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The profile editor's texts are English source keys (the key IS the English text), so they go through the language system: English shows
/// the key as it is, Arabic shows the translation the server's profile module ships. They used to be dotted ids (`profile.edit.title`) with an
/// Arabic text only, so in English the screen showed the raw id.
///
/// Mutation: put one of the old dotted ids back in `ProfileStrings` and the "no dotted id" case and the English case fail.
const _ar = {
  'Edit profile': 'تعديل الملف الشخصي',
  'Change profile photo': 'تغيير الصورة الشخصية',
  'Change cover': 'تغيير الغلاف',
  'Name': 'الاسم',
  'Bio': 'النبذة',
  'Change name': 'تغيير الاسم',
  'Edit bio': 'تعديل النبذة',
};

final _keys = <String>[
  ProfileStrings.editProfile,
  ProfileStrings.changeProfilephoto,
  ProfileStrings.changeCover,
  ProfileStrings.editName,
  ProfileStrings.editBio,
  ProfileStrings.changeTheUsername,
  ProfileStrings.editPersonalizedSignature,
];

Future<void> _pump(WidgetTester tester, String code) async {
  await tester.runAsync(() async {
    await HiveManager().saveData(
      KeysManager.USER_BOX,
      KeysManager.LANG_CODE_KEY,
      code,
    );
    await (await HiveManager().openBox(
      'language_bundles',
    )).put('ar', {'version': 1, 'strings': _ar});
  });
  await tester.pumpWidget(
    EasyLocalization(
      path: 'unused',
      fallbackLocale: const Locale('en'),
      saveLocale: false,
      assetLoader: const LocaleKeys(),
      startLocale: Locale(code),
      supportedLocales: const [Locale('ar'), Locale('en')],
      child: Builder(
        builder:
            (context) => MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: Scaffold(
                body: Column(children: [for (final k in _keys) Text(k.tr())]),
              ),
            ),
      ),
    ),
  );
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  late Directory tmp;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('edit_strings');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
    await EasyLocalization.ensureInitialized();
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold the box file for a moment.
    }
  });

  test('no editor text is a dotted id: the key is the English text', () {
    for (final k in _keys) {
      expect(RegExp(r'^[a-z_]+(\.[a-z_]+)+$').hasMatch(k), isFalse, reason: k);
      expect(
        _ar.containsKey(k),
        isTrue,
        reason: '$k has no Arabic in the profile module bundle',
      );
    }
  });

  testWidgets('in English every editor text shows as written', (tester) async {
    await _pump(tester, 'en');
    for (final k in _keys) {
      expect(find.text(k), findsOneWidget, reason: k);
    }
  });

  testWidgets('in Arabic every editor text is translated', (tester) async {
    await _pump(tester, 'ar');
    for (final k in _keys) {
      expect(find.text(_ar[k]!), findsWidgets, reason: k);
      expect(find.text(k), findsNothing, reason: k);
    }
  });
}
