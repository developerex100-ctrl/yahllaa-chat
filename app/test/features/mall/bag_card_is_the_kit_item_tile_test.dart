// A bag card is the kit's item tile (AppItemTile): the bag draws no card of its own, so the bag and every other feature's bag are one design.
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

  testWidgets('every bag card is an AppItemTile that shows the product name and its duration line', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Localization.load(const Locale('en'), translations: Translations(const {}));
    await registerStoreScreens(StoreFakes(arabic: false));
    await tester.pumpWidget(kitHost(const BagPage(), scaffold: false, dir: TextDirection.ltr));
    await settleStore(tester);

    final cards = find.byType(BagProductItem);
    expect(cards, findsWidgets);
    for (var i = 0; i < cards.evaluate().length; i++) {
      final tile = find.descendant(of: cards.at(i), matching: find.byType(AppItemTile));
      expect(tile, findsOneWidget, reason: 'bag card $i is not the kit tile');
      final widget = tester.widget<AppItemTile>(tile);
      expect(widget.title, isNotEmpty);
      expect(widget.subtitle, isNotEmpty);
    }
  });
}
