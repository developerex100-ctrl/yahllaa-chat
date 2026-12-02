// The gift button (`gifts.button`): the icon is the look's, the box around it is the same place in every look. Classic draws the
// 35 gift icon, picture_icons the 50 picture icon: the two sizes the room's button had before (`icon_controls`).
import 'package:flutter_test/flutter_test.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/animated_media/widgets/show_svga.dart';
import 'package:general/src/features/gift/gift_assets.dart';
import 'package:general/src/features/gift/gift_look.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_button.dart';

import 'gift_level_bar_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    for (final r in giftLooks) {
      lookRegistry.register(r);
    }
  });
  tearDown(Look.reset);

  Future<ShowSVGA> drawn(WidgetTester tester, Map<String, String> choice) async {
    Look.apply(choice);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(body: Center(child: GiftButton(myDataModel: const MyDataModel(), transport: FixedRecipientTransport()))),
      ),
    ));
    await tester.pump();
    return tester.widget<ShowSVGA>(find.byType(ShowSVGA));
  }

  testWidgets('no look chosen, an unknown one, and classic draw the classic icon', (tester) async {
    for (final choice in [const <String, String>{}, {GiftButtonLook.point: 'nope'}, {GiftButtonLook.point: 'classic'}]) {
      final svga = await drawn(tester, choice);
      expect(svga.svgaAssetPath, GiftAssets.giftButton, reason: '$choice');
      expect([svga.width, svga.height], [35.w, 35.h], reason: '$choice');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('picture_icons draws the picture icon, 50 by 50', (tester) async {
    final svga = await drawn(tester, {GiftButtonLook.point: 'picture_icons'});
    expect(svga.svgaAssetPath, GiftAssets.giftIconNew);
    expect([svga.width, svga.height], [50.w, 50.h]);
  });

  testWidgets('a look that is chosen but no longer registered draws the classic icon, and the choice changing redraws', (tester) async {
    var svga = await drawn(tester, {GiftButtonLook.point: 'picture_icons'});
    expect(svga.svgaAssetPath, GiftAssets.giftIconNew);
    Look.apply({GiftButtonLook.point: 'classic'});
    await tester.pump();
    expect(tester.widget<ShowSVGA>(find.byType(ShowSVGA)).svgaAssetPath, GiftAssets.giftButton);
    final kept = List.of(lookRegistry.all);
    addTearDown(() {
      lookRegistry.clear();
      kept.forEach(lookRegistry.register);
    });
    lookRegistry.clear();
    svga = await drawn(tester, {GiftButtonLook.point: 'picture_icons'});
    expect(svga.svgaAssetPath, GiftAssets.giftButton);
    expect(tester.takeException(), isNull);
  });

  test('the points and ids are the ones the server declares', () {
    expect(GiftButtonLook.point, 'gifts.button');
    expect([GiftButtonLook.classicId, GiftButtonLook.pictureIconsId], ['classic', 'picture_icons']);
    expect(GiftSheetLook.point, 'gifts.sheet');
    expect([GiftSheetLook.classicId, GiftSheetLook.modernId, GiftSheetLook.micoId, GiftSheetLook.nuoId, GiftSheetLook.zujajiId, GiftSheetLook.snapyId], ['classic', 'modern', 'mico', 'nuo', 'zujaji', 'snapy']);
    expect(giftLooks.map((r) => r.id), ['gifts.sheet#classic', 'gifts.sheet#modern', 'gifts.sheet#mico', 'gifts.sheet#nuo', 'gifts.sheet#zujaji', 'gifts.sheet#snapy', 'gifts.button#classic', 'gifts.button#picture_icons']);
  });
}
