import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/features/mall/mall.dart';
import 'package:general/src/features/mall/mall_assets.dart';
import 'package:general/src/features/mall/presentation/user_intro/user_intro_section.dart';

import '../../core/ui/identity_roles.dart';
import 'support/store_screens.dart';

/// Not a regression test: a SCREENSHOT TOOL for the store, the bag, the send sheet and the visitor's entrance list. Does nothing unless
/// STORE_SHOTS_DIR is set. It draws the way the phone does (the app's own theme, its design size, its font, real shadows, a pixel ratio of
/// 2.75) with the roles the server computes for the identity, in the light and the dark look, in English and in Arabic (right to left),
/// and beside every PNG writes `<name>.json`: where each text and each part of the screen is, in pixels, for a measure of the colours.
///
/// STORE_SHOTS_IDS (default `default,yellow_cream`), STORE_SHOTS_LANGS (default `en,ar`), STORE_SHOTS_LOOK (`light` or `dark`) and
/// STORE_SHOTS_SCREENS (a comma list of the names below) narrow the set. STORE_SHOTS_SERVER is the backend checkout the Arabic is read
/// from (default: the one next to this tree): the app ships no Arabic of its own, every `.tr()` answers from the texts the server hands it
/// (`database/i18n/app/ar.json` and the `Modules/*/Resources/i18n/app/ar.json` files).
Future<void> _font(String family, List<String> paths) async {
  final l = FontLoader(family);
  for (final path in paths) {
    final f = File(path);
    if (f.existsSync()) l.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  }
  await l.load();
}

const _pixelRatio = 2.75;

/// The Arabic the server hands the app, in the order its importer reads it: the base file first, then every feature's by module name, a
/// later file writing over an earlier one for the same key. Blank texts are no text.
Map<String, String> _serverArabic(String serverRepo) {
  final files = <File>[File('$serverRepo/database/i18n/app/ar.json')];
  final modules = Directory('$serverRepo/Modules').listSync().whereType<Directory>().toList()..sort((a, b) => a.path.compareTo(b.path));
  for (final dir in modules) {
    files.add(File('${dir.path}/Resources/i18n/app/ar.json'));
  }
  final out = <String, String>{};
  for (final file in files) {
    if (!file.existsSync()) continue;
    (jsonDecode(file.readAsStringSync()) as Map<String, dynamic>).forEach((key, text) {
      if (text is String && text.isNotEmpty) out[key] = text;
    });
  }
  return out;
}

class _Screen {
  const _Screen(this.home, {this.act, this.empty = false});

  final Widget Function() home;

  /// The store answers with no product at all.
  final bool empty;

  /// What the person does before the picture is taken.
  final Future<void> Function(WidgetTester tester)? act;
}

void main() {
  final out = Platform.environment['STORE_SHOTS_DIR'];
  final enabled = out != null && out.isNotEmpty;
  final server = Platform.environment['STORE_SHOTS_SERVER'] ?? 'E:/New projects/MeowLive_new/_wt/rasha-ware-kind';
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', [for (final face in ['Regular', 'Medium', 'Bold']) 'assets/fonts/app/NotoSans-$face.ttf']);
    await _font('Roboto', ['C:/Windows/Fonts/arial.ttf']);
    // NotoSans has no Arabic letters: the phone draws them from its system font (the theme's `fontFamilyFallback` is `sans-serif`).
    await _font('sans-serif', ['C:/Windows/Fonts/segoeui.ttf', 'C:/Windows/Fonts/segoeuib.ttf']);
    await _font('MaterialIcons', ['C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf']);
    Directory(out).createSync(recursive: true);
    await openStoreHive();
  });

  Future<void> tapItem(WidgetTester t, int index) async {
    await t.tap(find.byType(BagProductItem).at(index));
    await settleStore(t);
  }

  final screens = <String, _Screen>{
    'store': _Screen(() => const MallPage()),
    // a store that arrived empty: every tab shows the kit's empty state
    'store_empty': _Screen(() => const MallPage(), empty: true),
    'bag_empty': _Screen(() => const BagPage(), empty: true),
    // the worn bubble is selected when the bag opens: its button says "Un use"
    'bag_worn': _Screen(() => const BagPage()),
    // an item that is not worn: Send and Use
    'bag': _Screen(() => const BagPage(), act: (t) => tapItem(t, 1)),
    // the sheet the Send button opens
    'send_sheet': _Screen(() => const BagPage(), act: (t) async {
      await tapItem(t, 1);
      await t.tap(find.widgetWithText(ElevatedButton, StringManager.send.tr()));
      await settleStore(t);
    }),
    'honor': _Screen(() => const Scaffold(body: Padding(padding: EdgeInsets.all(16), child: UserIntroSection(userId: '1')))),
  };

  final identities = loadIdentities();
  final onlyScreens = Platform.environment['STORE_SHOTS_SCREENS']?.split(',');
  final onlyLook = Platform.environment['STORE_SHOTS_LOOK'];
  final langs = (Platform.environment['STORE_SHOTS_LANGS'] ?? 'en,ar').split(',');
  for (final id in (Platform.environment['STORE_SHOTS_IDS'] ?? 'default,yellow_cream').split(',')) {
    for (final lang in langs) {
      for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
        if (onlyLook != null && onlyLook != look.name) continue;
        for (final s in screens.entries) {
          if (onlyScreens != null && !onlyScreens.contains(s.key)) continue;
          final name = '${id}_${lang}_${look.name}_${s.key}';
          testWidgets(name, (tester) async {
            if (!enabled) return;
            final arabic = lang == 'ar';
            // The test engine paints a shadow as a hard black outline unless debugDisableShadows is off; a phone paints it soft.
            debugDisableShadows = false;
            addTearDown(() => AppThemeMode.setForTest(null));
            addTearDown(() async => di.reset());
            PanelColors.install({'version': id, 'light': identities[id]!['light'], 'dark': identities[id]!['dark']});
            AppThemeMode.setForTest(look);
            // a file write under the test's fake clock never finishes: it runs on the real one
            await tester.runAsync(() => Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, lang));
            Localization.load(Locale(lang), translations: Translations(arabic ? _serverArabic(server) : const {}));
            await registerStoreScreens(StoreFakes(arabic: arabic, empty: s.value.empty));
            // what the wallet puts in the store's two places (a coin and the balance); the store knows no wallet by name
            Places.register(
              'wallet.coin_icon',
              PlaceEntry(id: 'shots', data: {'build': (Map<String, Object?> a) => Image.asset(a['fallbackAsset']! as String, width: (a['width'] as num?)?.toDouble() ?? 20)}),
            );
            Places.register('wallet.balance', PlaceEntry(id: 'shots', data: {'snapshot': ValueNotifier<Map<String, Object?>?>({'coins': 12500})}));

            tester.view.physicalSize = const Size(400, 900) * _pixelRatio;
            tester.view.devicePixelRatio = _pixelRatio;
            addTearDown(tester.view.reset);
            final key = GlobalKey();
            await tester.pumpWidget(ScreenUtilInit(
              designSize: const Size(400, 900),
              minTextAdapt: true,
              builder: (_, __) => AppLook(
                builder: (context, l) => RepaintBoundary(
                  key: key,
                  child: MaterialApp(
                    debugShowCheckedModeBanner: false,
                    locale: Locale(lang),
                    supportedLocales: const [Locale('en'), Locale('ar')],
                    localizationsDelegates: const [
                      GlobalMaterialLocalizations.delegate,
                      GlobalWidgetsLocalizations.delegate,
                      GlobalCupertinoLocalizations.delegate,
                    ],
                    theme: l.theme,
                    darkTheme: l.theme,
                    themeMode: l.themeMode,
                    home: s.value.home(),
                  ),
                ),
              ),
            ));
            await tester.runAsync(() async {
              final ctx = tester.element(find.byType(Scaffold).first);
              for (final p in [MallAssets.coinPayment, MallAssets.playCircle]) {
                await precacheImage(AssetImage(p), ctx);
              }
            });
            await settleStore(tester);
            await s.value.act?.call(tester);
            await tester.pump(const Duration(milliseconds: 400));

            final rects = <Map<String, Object?>>[];
            void note(String kind, Element e, [String text = '']) {
              final box = e.renderObject;
              if (box is! RenderBox || !box.attached || !box.hasSize) return;
              final o = box.localToGlobal(Offset.zero);
              rects.add({'kind': kind, 'text': text, 'x': o.dx, 'y': o.dy, 'w': box.size.width, 'h': box.size.height});
            }
            for (final e in find.byType(Text).evaluate()) {
              final t = (e.widget as Text).data ?? (e.widget as Text).textSpan?.toPlainText() ?? '';
              if (t.isNotEmpty) note('text', e, t);
            }
            for (final e in find.byType(ElevatedButton).evaluate()) {
              note('button', e);
            }
            for (final e in find.byType(TabBar).evaluate()) {
              note('tabbar', e);
            }
            for (final e in find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).border != null).evaluate()) {
              note('frame', e);
            }
            await tester.runAsync(() async {
              final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
              final img = await boundary.toImage(pixelRatio: _pixelRatio);
              final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
              File('$out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
              File('$out/$name.json').writeAsStringSync(jsonEncode({'ratio': _pixelRatio, 'width': img.width, 'height': img.height, 'rects': rects}));
            });
            // the binding checks the painting switches before the tear-downs run
            debugDisableShadows = true;
          }, timeout: const Timeout(Duration(seconds: 60)));
        }
      }
    }
  }
}
