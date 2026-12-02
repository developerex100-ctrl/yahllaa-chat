import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/home_cards/ranking_home_cards.dart';
import 'package:general/src/features/ranking/ranking_assets.dart';
import 'package:general/src/features/ranking/ranking_module.dart';

import 'ranking_server_fake.dart';

/// The two home cards (wealth and charm rankings) are pictures with CUT corners: the art is transparent there. A colour under the picture
/// (the dark `underArt` of the boards) showed through as four dark squares on the page, plain to see on the light page. Measured on what is
/// PAINTED: a transparent pixel of the art, found in the art itself, is looked up where the card draws it, and the page must be there.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Hive.init(Directory.systemTemp.createTempSync('ranking_home_cards_backing').path);

  setUp(() async {
    await di.reset();
    di.registerSingleton<DioFactory>(RankingDioFactory(Dio()..httpClientAdapter = RankingServerAdapter()));
    Places.clear();
    RankingModule().registerDependencies(di);
  });

  tearDown(() async {
    await di.reset();
    Places.clear();
  });

  testWidgets('the cut corners of the home cards show the page, not a colour under the picture', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    const page = Color(0xFFFF00FF);
    final key = GlobalKey();
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(400, 900),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: RepaintBoundary(
              key: key,
              child: const ColoredBox(color: page, child: Column(children: [SizedBox(height: 60), RankingHomeCards()])),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final context = tester.element(find.byType(Scaffold));
    await tester.runAsync(() => Future.wait([
          precacheImage(AssetImage(RankingAssets.icWrBg), context),
          precacheImage(AssetImage(RankingAssets.icCrBg), context),
        ]));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final card = find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).image != null);
    expect(card, findsNWidgets(2), reason: 'the wealth card and the charm card');
    final shot = (await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      return (image.width, (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!);
    }))!;
    final origin = tester.getTopLeft(find.byKey(key));

    final arts = [RankingAssets.icWrBg, RankingAssets.icCrBg];
    for (var i = 0; i < 2; i++) {
      final art = (await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(File(arts[i]).readAsBytesSync());
        final image = (await codec.getNextFrame()).image;
        return (image.width, image.height, (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!);
      }))!;
      final rect = tester.getRect(card.at(i)).shift(-origin);
      // The four corners of the art, a pixel in from the edge: transparent in the art itself.
      for (final corner in [(2, 2), (art.$1 - 3, 2), (2, art.$2 - 3), (art.$1 - 3, art.$2 - 3)]) {
        final alpha = art.$3.getUint8((corner.$2 * art.$1 + corner.$1) * 4 + 3);
        expect(alpha, lessThan(8), reason: 'the corner $corner of the art is cut');
        // Where the card draws it (the art fills the card): the page, whatever was painted under the picture.
        final x = (rect.left + (corner.$1 / art.$1) * rect.width).round().clamp(0, shot.$1 - 1);
        final y = (rect.top + (corner.$2 / art.$2) * rect.height).round();
        final at = (y * shot.$1 + x) * 4;
        final seen = Color.fromARGB(255, shot.$2.getUint8(at), shot.$2.getUint8(at + 1), shot.$2.getUint8(at + 2));
        expect(seen, page, reason: 'card $i, corner $corner: the cut corner shows $seen, not the page');
      }
    }
  });
}
