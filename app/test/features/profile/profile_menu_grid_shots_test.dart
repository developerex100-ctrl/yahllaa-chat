import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart' show Hive, KeysManager, ImageWidget;
import 'package:general/src/features/achievement/medals_module.dart' show medalsMenuEntry;
import 'package:general/src/features/badges/badges_module.dart' show badgesMenuEntry;
import 'package:general/src/features/cp/cp_module.dart' show cpMenuEntry;
import 'package:general/src/features/customer_service/customer_service_module.dart' show supportMenuEntry;
import 'package:general/src/features/daily_prize/daily_prize_module.dart' show dailyPrizeMenuEntry;
import 'package:general/src/features/family/family_slots.dart' show familyMenuEntry;
import 'package:general/src/features/levels/levels_module.dart' show levelsMenuEntry;
import 'package:general/src/features/mall/mall_module.dart' show mallMenuEntry;
import 'package:general/src/features/profile/presentation/profile/view/profile_screen.dart';
import 'package:general/src/features/vip/vip_module.dart' show vipMenuEntry;
import 'package:general/src/features/wallet/wallet_module.dart' show walletMenuEntry;
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

import '../../support/translation_files.dart';
import 'profile_walk_harness.dart';

/// Not a regression test: a SCREENSHOT TOOL. Does nothing unless MENU_GRID_SHOTS (where the PNGs go) is set. It draws the profile page
/// with the real entries of the features, in Arabic (the real translation: MENU_GRID_I18N_ROOT is the server checkout, every
/// `Modules/*/Resources/i18n/app/ar.json` and `resources/lang/ar.json`), light and dark, with the pictures loaded.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

void main() {
  final out = Platform.environment['MENU_GRID_SHOTS'];
  final root = Platform.environment['MENU_GRID_I18N_ROOT'];
  final enabled = out != null && out.isNotEmpty && root != null && root.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  final sets = <String, List<ProfileMenuEntry>>{
    'ten': [walletMenuEntry, levelsMenuEntry, vipMenuEntry, mallMenuEntry, cpMenuEntry, familyMenuEntry, medalsMenuEntry, badgesMenuEntry, dailyPrizeMenuEntry, supportMenuEntry],
    'four': [levelsMenuEntry, vipMenuEntry, mallMenuEntry, supportMenuEntry],
    'one': [levelsMenuEntry, supportMenuEntry],
  };

  for (final dark in [false, true]) {
    for (final e in sets.entries) {
      final look = dark ? 'dark' : 'light';
      testWidgets('grid_${e.key}_$look', (tester) async {
        await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
        await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
        await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
        Directory(out!).createSync(recursive: true);
        final hiveDir = Directory.systemTemp.createTempSync('menu_grid_shots_hive_');
        addTearDown(() {
          try {
            hiveDir.deleteSync(recursive: true);
          } on FileSystemException {
            // left for the OS temp cleanup
          }
        });
        await tester.runAsync(() async {
          Hive.init(hiveDir.path);
          await Hive.openBox(KeysManager.USER_BOX);
          final map = <String, dynamic>{...translationsOf('ar')};
          final base = File('$root/resources/lang/ar.json');
          if (base.existsSync()) map.addAll(jsonDecode(base.readAsStringSync()) as Map<String, dynamic>);
          for (final d in Directory('$root/Modules').listSync().whereType<Directory>()) {
            final f = File('${d.path}/Resources/i18n/app/ar.json');
            if (f.existsSync()) map.addAll(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
          }
          Localization.load(const Locale('ar'), translations: Translations(map));
          await initializeDateFormatting('ar');
          await Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, 'ar');
        });
        walkSetUp();
        profileMenuEntries.clear();
        for (final entry in e.value) {
          profileMenuEntries.register(entry);
        }
        await pumpWalk(tester, const ProfilePage(), dark: dark, rtl: true, me: myFull);
        // an asset picture is decoded off the test clock: every picture the page asks for is loaded before the frame is taken
        final ctx = tester.element(find.byType(ProfilePage));
        final pictures = tester.widgetList<ImageWidget>(find.byType(ImageWidget)).map((w) => w.image).where((i) => i.isNotEmpty && !i.contains('.svg')).toSet();
        await tester.runAsync(() async {
          for (final p in pictures) {
            await precacheImage(AssetImage(p), ctx);
          }
        });
        await tester.pump(const Duration(milliseconds: 300));
        await tester.runAsync(() async {
          final view = tester.binding.renderViews.first;
          final layer = view.debugLayer! as OffsetLayer;
          final img = await layer.toImage(view.paintBounds, pixelRatio: 1);
          final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
          File('$out/grid_${e.key}_$look.png').writeAsBytesSync(bytes.buffer.asUint8List());
        });
        profileMenuEntries.clear();
        await walkTearDown();
      }, skip: !enabled);
    }
  }
}
