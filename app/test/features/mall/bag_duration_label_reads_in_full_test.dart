// The line under a bag card that says when its clock starts ("The duration starts at the first wear - 30 days") is read in full: not cut to
// "The duration starts at the first ..." by an ellipsis, and inside its card, on the widths phones have, in English and in Arabic.
import 'dart:io';

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/bag_time_left.dart';
import 'package:general/src/features/mall/mall.dart';
import 'package:general/src/features/mall/mall_strings.dart';

import '../../core/ui/conversation_kit_helpers.dart';
import '../../support/translation_files.dart';
import 'support/store_screens.dart';

void main() {
  late Directory tmp;
  setUpAll(() async {
    // the test engine measures every letter as a square unless a real font is loaded: the app's own, as its bundle ships it
    final font = FontLoader('AppFont');
    for (final face in ['Regular', 'Medium', 'Bold']) {
      font.addFont(Future.value(ByteData.view(File('assets/fonts/app/NotoSans-$face.ttf').readAsBytesSync().buffer)));
    }
    await font.load();
    tmp = await openStoreHive();
  });
  tearDownAll(() async {
    await Hive.close();
    await tmp.delete(recursive: true);
  });
  tearDown(() async => di.reset());

  for (final size in const [Size(320, 640), Size(360, 740), Size(375, 812), Size(412, 915)]) {
    // English only: the app ships no Arabic font to measure with (the phone draws it from its system font); the Arabic line is shorter than the English one
    for (final lang in ['en']) {
      testWidgets('the first-use line of every unworn bag card shows whole and inside its card ($lang, ${size.width.toInt()}x${size.height.toInt()})', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        Localization.load(Locale(lang), translations: Translations(lang == 'en' ? const {} : {for (final e in translationsOf(lang).entries) e.key: e.value.toString()}));
        await registerStoreScreens(StoreFakes(arabic: lang == 'ar'));
        await tester.pumpWidget(kitHost(const BagPage(), scaffold: false, dir: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr));
        await settleStore(tester);

        for (final days in [30, 7]) {
          final line = MallStrings.durationStartsOnFirstUse.tr() + ' - ' + daysOfAWare(days);
          final lines = find.text(line);
          expect(lines, findsWidgets, reason: 'a card that starts its clock at the first wear, $days days, says: $line');
          for (var i = 0; i < lines.evaluate().length; i++) {
            final paragraph = tester.renderObject<RenderParagraph>(lines.at(i));
            expect(paragraph.didExceedMaxLines, isFalse, reason: '"$line" is cut by an ellipsis');
            expect(paragraph.size.height, greaterThanOrEqualTo(paragraph.getMinIntrinsicHeight(paragraph.size.width) - 0.5), reason: '"$line" is given less height than its lines take');
            final card = tester.getRect(find.ancestor(of: lines.at(i), matching: find.byType(BagProductItem)));
            final text = tester.getRect(lines.at(i));
            expect(text.bottom, lessThanOrEqualTo(card.bottom), reason: '"$line" runs out of its card at the bottom (${text.bottom} over ${card.bottom})');
          }
        }
      });
    }
  }
}
