import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/levels/api.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_bloc.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_event.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_state.dart';
import 'package:general/src/features/levels/domain/charge_level_entity.dart';
import 'package:general/src/features/levels/domain/level_badges_entity.dart';
import 'package:general/src/features/levels/domain/level_entity.dart';
import 'package:general/src/features/levels/domain/levels_badges_uc.dart';
import 'package:general/src/features/levels/domain/user_levels_entity.dart';
import 'package:general/src/features/levels/domain/user_levels_uc.dart';
import 'package:general/src/features/levels/view/level_page.dart';
import 'package:general/src/features/levels_charge/levels_charge_module.dart';
import 'package:general/src/features/wallet/wallet_assets.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

/// Not a regression test: a SCREENSHOT TOOL for the level pages in the real Arabic (the texts the server ships) with real fonts.
/// Does nothing unless LEVELS_SHOTS_DIR (where the pictures go) and LEVELS_I18N_ROOT (the server's `Modules` folder) are set.
/// LEVELS_IDENTITIES_DIR holds `<identity>.json` (`{light:{roles}, dark:{roles}}`, the panel's six colours as the app installs them).
/// One picture per identity x look x page (wealth, charm, charge) x bar (0% and 60%): `<identity>_<look>_<page>_p<0|60>.png`,
/// and, for the `default` identity only, one at level 1 (the text "Wealth level 1"): `default_<look>_<page>_lv1.png`, and at a system font
/// of 1.5 and 2 times (`_x15`, `_x2`, the wealth, charm and charge pages): the card grows with its text.
/// The wallet's coin and diamond are drawn the way the wallet draws them (its pictures in the `wallet.coin_icon` place), so the faint picture
/// of the cards is seen.
/// LEVELS_BG_DIR (optional) also gets, for every picture, `<name>_bg.png` (the same screen with the ink taken out of every text of the card, so
/// what is left is what is painted BEHIND the texts) and `<name>.rects.txt` (`x y width height text` of each text of the card, in the pixels of
/// the picture): the contrast of each text with what is behind it is read from those two.
class _NoB implements LevelsBadgesUc {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _NoU implements UserLevelsUc {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}


class _Bloc extends LevelBloc {
  _Bloc() : super(levelsBadgesUc: _NoB(), userLevelUc: _NoU());
  void show(AllLevelsState s) => emit(s);
  @override
  void add(LevelsEvent event) {}
}

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

/// What the user has on the four ladders: at the start (level 0, nothing), in the middle (level 12, 60% of the way) or just past the first
/// step (level 1: 538 of the 500 to 595 of the shipped ladder, so 40% of the way and 57 to go); and how big the system font of the phone is.
typedef _Where = ({String tag, int percent, int level, double scale});

const _start = (tag: 'p0', percent: 0, level: 0, scale: 1.0);
const _middle = (tag: 'p60', percent: 60, level: 12, scale: 1.0);
const _levelOne = (tag: 'lv1', percent: 40, level: 1, scale: 1.0);
const _bigFont = (tag: 'x15', percent: 60, level: 12, scale: 1.5);
const _biggestFont = (tag: 'x2', percent: 60, level: 12, scale: 2.0);

AllLevelsState _stateAt(_Where at) {
  final percent = at.percent;
  final lv = at.level;
  final one = lv == 1;
  final started = lv > 0;
  final frac = percent / 100;
  return AllLevelsState(
    levelsBadgesRequest: RequestState.loaded,
    levelsBadges: const BadgesEntity(
      sender: [LevelBadgesEntity(minlevel: 1, maxlevel: 10, badge: ''), LevelBadgesEntity(minlevel: 11, maxlevel: 20, badge: ''), LevelBadgesEntity(minlevel: 21, maxlevel: 30, badge: '')],
      reciver: [LevelBadgesEntity(minlevel: 1, maxlevel: 10, badge: ''), LevelBadgesEntity(minlevel: 11, maxlevel: 20, badge: ''), LevelBadgesEntity(minlevel: 21, maxlevel: 30, badge: '')],
      charge: [LevelBadgesEntity(minlevel: 1, maxlevel: 3, badge: ''), LevelBadgesEntity(minlevel: 4, maxlevel: 6, badge: ''), LevelBadgesEntity(minlevel: 7, maxlevel: 10, badge: '')],
    ),
    userLevelsRequest: RequestState.loaded,
    userLevels: UserLevelsEntity(
      level: LevelEntity(
        senderNum: one ? 538 : started ? 5200 : 0,
        senderLevel: lv,
        nextSenderLevel: lv + 1,
        senderPer: percent.toDouble(),
        remSenderLevel: one ? 57 : started ? 3100 : 500,
        reciverNum: one ? 538 : started ? 2400 : 0,
        reciverLevel: lv,
        nextReciverLevel: lv + 1,
        reciverPer: percent.toDouble(),
        remReceiverLevel: one ? 57 : started ? 1800 : 500,
      ),
      chargeLevel: ChargeLevelEntity(
        currentLevel: one ? 1 : started ? 3 : 0,
        nextLevel: one ? 2 : started ? 4 : 1,
        currentExp: one ? 1500 : started ? 52000 : 0,
        remaining: one ? 2500 : started ? 31000 : 1000,
        progress: frac,
        expCharge: 1,
      ),
    ),
  );
}

void main() {
  final out = Platform.environment['LEVELS_SHOTS_DIR'] ?? '';
  final root = Platform.environment['LEVELS_I18N_ROOT'] ?? '';
  final identities = Platform.environment['LEVELS_IDENTITIES_DIR'] ?? '';
  final behind = Platform.environment['LEVELS_BG_DIR'] ?? '';
  final enabled = out.isNotEmpty && root.isNotEmpty && identities.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    Hive.init(Directory.systemTemp.createTempSync('levels_match_shots').path);
    await Hive.openBox(KeysManager.USER_BOX);
    final map = <String, dynamic>{};
    for (final m in ['Levels', 'LevelsCharge']) {
      map.addAll(jsonDecode(File('$root/$m/Resources/i18n/app/ar.json').readAsStringSync()) as Map<String, dynamic>);
    }
    Localization.load(const Locale('ar'), translations: Translations(map));
    await initializeDateFormatting('ar');
    await Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, 'ar');
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
    if (behind.isNotEmpty) Directory(behind).createSync(recursive: true);
  });
  tearDown(() async {
    levelTabSlot.clear();
    Places.clearPlace('wallet.coin_icon');
    AppFeatures.reset();
    await GetIt.instance.reset();
  });

  /// What the wallet puts in the `wallet.coin_icon` place (see `WalletModule`): the picture asked for by `kind`, else the coin it falls back to.
  void fillCoinPlace() {
    Places.clearPlace('wallet.coin_icon');
    Places.register(
      'wallet.coin_icon',
      PlaceEntry(id: 'coin', data: {
        'build': (Map<String, Object?> args) {
          final asset = WalletAssets.byKind(args['kind']) ?? WalletAssets.byKind(args['fallbackKind']) ?? WalletAssets.coin;
          return Image.asset(asset, width: (args['width'] as num?)?.toDouble(), fit: args['fit'] as BoxFit?);
        },
      }),
    );
  }

  Future<void> shot(WidgetTester t, String file) async {
    await t.runAsync(() async {
      final view = t.binding.renderViews.first;
      final layer = view.debugLayer! as OffsetLayer;
      final img = await layer.toImage(view.paintBounds, pixelRatio: 1);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File(file).writeAsBytesSync(bytes.buffer.asUint8List());
    });
  }

  /// Where each text of the card is (in the pixels of the picture) and the same screen with the ink taken out of every text of the card, the
  /// layout untouched: what is left behind the texts is what each text is read on.
  Future<void> behindTheTexts(WidgetTester t, String base) async {
    final texts = find.descendant(of: find.byKey(const ValueKey('level_card')), matching: find.byType(RichText));
    final rects = StringBuffer();
    for (final text in t.widgetList<RichText>(texts)) {
      final r = t.getRect(find.byWidget(text));
      final scale = t.view.devicePixelRatio;
      rects.writeln('${r.left * scale} ${r.top * scale} ${r.width * scale} ${r.height * scale} ${text.text.toPlainText()}');
    }
    for (final paragraph in t.renderObjectList<RenderParagraph>(texts)) {
      final span = paragraph.text as TextSpan;
      paragraph.text = TextSpan(text: span.text, children: span.children, style: span.style?.copyWith(color: const Color(0x00000000)));
    }
    await t.pump();
    await shot(t, '${base}_bg.png');
    File('$base.rects.txt').writeAsStringSync(rects.toString());
  }

  Future<void> shootIdentity(WidgetTester t, String name) async {
    {
      final roles = jsonDecode(File('$identities/$name.json').readAsStringSync()) as Map<String, dynamic>;
      final numbers = StringBuffer();
      for (final dark in [false, true]) {
        final look = dark ? 'dark' : 'light';
        // the test config re-installs the bundled colours in every setUp, so the identity goes in inside the test
        PanelColors.install({'version': name, 'light': roles['light'], 'dark': roles['dark']});
        AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
        ConstantsManager.colorsNotifier.value++;
        final accent = AppRole.accent;
        final ink = LevelCard.inkFor(accent, AppRole.onAccent);
        final panel = LevelCard.panelFor(accent, ink);
        numbers.writeln('$name $look: card #${accent.toARGB32().toRadixString(16)} ink #${ink.toARGB32().toRadixString(16)} '
            'ink/card ${ColorManager.contrastRatio(ink, accent).toStringAsFixed(2)} ink/panel ${ColorManager.contrastRatio(ink, panel).toStringAsFixed(2)}');
        for (final page in ['wealth', 'charm', 'charge']) {
          for (final at in [
            _start,
            _middle,
            if (name == 'default') _levelOne,
            if (name == 'default') ...[_bigFont, _biggestFont],
          ]) {
            levelTabSlot.clear();
            fillCoinPlace();
            if (page == 'charge') LevelsChargeModule().registerDependencies(GetIt.instance);
            final bloc = _Bloc();
            if (GetIt.instance.isRegistered<LevelBloc>()) GetIt.instance.unregister<LevelBloc>();
            GetIt.instance.registerSingleton<LevelBloc>(bloc);
            bloc.show(_stateAt(at));
            // the phone of the owner: the real app theme (AppLook), the design size and the options of `core/app.dart`, a 400x900 screen at 2.75
            t.view.devicePixelRatio = 2.75;
            t.view.physicalSize = const Size(400, 900) * 2.75;
            await t.pumpWidget(ScreenUtilInit(
              designSize: const Size(400, 900),
              minTextAdapt: true,
              splitScreenMode: true,
              ensureScreenSize: true,
              useInheritedMediaQuery: true,
              enableScaleText: () => true,
              builder: (_, __) => AppLook(
                builder: (context, l) {
                  final themed = l.theme.copyWith(textTheme: l.theme.textTheme.apply(fontFamily: 'AppFont'));
                  return MaterialApp(
                    debugShowCheckedModeBanner: false,
                    theme: themed,
                    darkTheme: themed,
                    themeMode: l.themeMode,
                    builder: (c, w) => MediaQuery(
                      data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(at.scale)),
                      child: Directionality(textDirection: TextDirection.rtl, child: w!),
                    ),
                    home: LevelPage(index: {'wealth': 0, 'charm': 1, 'charge': 2}[page]),
                  );
                },
              ),
            ));
            await t.pump(const Duration(milliseconds: 300));
            // the wallet's pictures decode on a real clock, not the test's: have them ready before the page draws them
            final context = t.element(find.byType(Scaffold).first);
            await t.runAsync(() => Future.wait([
                  precacheImage(AssetImage(WalletAssets.coin), context),
                  precacheImage(AssetImage(WalletAssets.diamondsIcon), context),
                ]));
            await t.pump(const Duration(milliseconds: 600));
            await shot(t, '$out/${name}_${look}_${page}_${at.tag}.png');
            if (behind.isNotEmpty) await behindTheTexts(t, '$behind/${name}_${look}_${page}_${at.tag}');
            await t.pumpWidget(const SizedBox());
          }
        }
        AppThemeMode.setForTest(null);
      }
      File('$out/$name.numbers.txt').writeAsStringSync(numbers.toString());
      t.view.reset();
    }
  }

  // A server with no level at all: the page is the kit's empty state. One picture per look x direction (`empty_<look>_<dir>.png`).
  for (final dark in [false, true]) {
    for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
      testWidgets('empty state ${dark ? 'dark' : 'light'} ${dir.name}', (t) async {
        AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
        ConstantsManager.colorsNotifier.value++;
        levelTabSlot.clear();
        final bloc = _Bloc();
        GetIt.instance.registerSingleton<LevelBloc>(bloc);
        bloc.show(const AllLevelsState(
          levelsBadgesRequest: RequestState.empty,
          levelsBadges: BadgesEntity(),
          userLevelsRequest: RequestState.loaded,
        ));
        t.view.devicePixelRatio = 2.75;
        t.view.physicalSize = const Size(400, 900) * 2.75;
        await t.pumpWidget(ScreenUtilInit(
          designSize: const Size(400, 900),
          minTextAdapt: true,
          splitScreenMode: true,
          ensureScreenSize: true,
          useInheritedMediaQuery: true,
          enableScaleText: () => true,
          builder: (_, __) => AppLook(
            builder: (context, l) {
              final themed = l.theme.copyWith(textTheme: l.theme.textTheme.apply(fontFamily: 'AppFont'));
              return MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: themed,
                darkTheme: themed,
                themeMode: l.themeMode,
                builder: (c, w) => Directionality(textDirection: dir, child: w!),
                home: const LevelPage(),
              );
            },
          ),
        ));
        await t.pump(const Duration(milliseconds: 600));
        await shot(t, '$out/empty_${dark ? 'dark' : 'light'}_${dir.name}.png');
        await t.pumpWidget(const SizedBox());
        AppThemeMode.setForTest(null);
        t.view.reset();
      }, skip: !enabled);
    }
  }

  for (final name in ['default', 'red', 'yellow_cream']) {
    testWidgets('shots $name', (t) async {
      // the test engine paints a shadow as a hard black outline unless this is off; a phone paints it soft. Put back before the test ends:
      // the binding checks the painting variables before the tear-downs run.
      debugDisableShadows = false;
      try {
        await shootIdentity(t, name);
      } finally {
        debugDisableShadows = true;
      }
    }, skip: !enabled);
  }
}
