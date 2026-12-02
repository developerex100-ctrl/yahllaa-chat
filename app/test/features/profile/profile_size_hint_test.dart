import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/presentation/common/profile_image_sizes.dart';
import 'package:general/src/features/profile/presentation/common/profile_size_hint.dart';
import 'package:general/src/features/profile/profile_strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The upload sheets of the profile picture and the cover say which size to pick: one English source key with {width}x{height}
/// placeholders (no number inside the sentence), the Arabic from the server's profile bundle, and the numbers fixed: cover 1080x890, profile picture 512x512.
///
/// Mutation: write a number into the key text, or change the 0.38 factor, and the cases below fail.
const _ar = {
  'Preferred size {width}×{height}': 'المقاس المفضّل {width}×{height}',
  'Preferred size {width}×{height}, square (shown round)':
      'المقاس المفضّل {width}×{height}، مربّعة (تظهر دائرية)',
};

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
                body: Column(
                  children: [
                    Text(ProfileSizeHint.cover()),
                    Text(ProfileSizeHint.avatar()),
                  ],
                ),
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
    tmp = await Directory.systemTemp.createTemp('size_hint');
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

  test('the keys are English text with placeholders and no digit', () {
    for (final k in [
      ProfileStrings.preferredCoverSize,
      ProfileStrings.preferredAvatarSize,
    ]) {
      expect(RegExp(r'\d').hasMatch(k), isFalse, reason: k);
      expect(k, allOf(contains('{width}'), contains('{height}')));
      expect(_ar.containsKey(k), isTrue);
    }
  });

  test('the sizes are fixed numbers, not read from the screen', () {
    expect(
      (ProfileImageSizes.coverWidth, ProfileImageSizes.coverHeight),
      (1080, 890),
    );
    expect(ProfileImageSizes.avatarSide, 512);
  });

  testWidgets('in English both hints show the real numbers', (tester) async {
    await _pump(tester, 'en');
    expect(find.text('Preferred size 1080×890'), findsOneWidget);
    expect(
      find.text('Preferred size 512×512, square (shown round)'),
      findsOneWidget,
    );
  });

  testWidgets('in Arabic both hints are translated with the same numbers', (
    tester,
  ) async {
    await _pump(tester, 'ar');
    expect(find.text('المقاس المفضّل 1080×890'), findsOneWidget);
    expect(
      find.text('المقاس المفضّل 512×512، مربّعة (تظهر دائرية)'),
      findsOneWidget,
    );
  });
}
