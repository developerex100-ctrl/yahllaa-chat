import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/components/rank_header_scrim.dart';
import 'package:general/src/features/ranking/presentation/components/rank_board_view.dart';
import 'package:general/src/features/ranking/presentation/rank_screen.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_tab_bar.dart';
import 'package:general/src/features/ranking/ranking_module.dart';

import 'ranking_server_fake.dart';
import '../../support/panel_colors_fixture.dart';

/// The title, the tab row and the period pills are written in the white `onDark` over the board's picture, and the pictures run from near
/// white (the Room hall) to gold (the wealth board): the title read 1.1 to 3:1 there, the tabs the same. The ranking screens lay a veil
/// (`RankHeaderScrim`) over the picture under those three rows. Here it is measured on what is PAINTED, over the worst picture there can
/// be (white), and the screens are read for what it has to cover; `ranking_header_over_pictures_test.dart` does the same over the real
/// pictures.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Hive.init(Directory.systemTemp.createTempSync('ranking_header_scrim').path);

  const white = Color(0xFFFFFFFF);

  Color pixel(ByteData data, int width, int x, int y) {
    final i = (y * width + x) * 4;
    return Color.fromARGB(255, data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2));
  }

  final identityDir = Directory('E:/New projects/_ops/qa/panel-colors/six');
  final identities = <String>[
    'bundled',
    for (final n in ['default', 'red', 'yellow_cream']) if (File('${identityDir.path}/$n.json').existsSync()) n,
  ];

  void install(String id, bool dark) {
    final roles = jsonDecode(
      File(id == 'bundled' ? panelColorsFixturePath : '${identityDir.path}/$id.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    PanelColors.install({'version': id, 'light': roles['light'], 'dark': roles['dark']});
    AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
    ConstantsManager.colorsNotifier.value++;
  }

  tearDown(() => AppThemeMode.setForTest(null));

  for (final id in identities) {
    for (final dark in [false, true]) {
      testWidgets('$id ${dark ? 'dark' : 'light'}: over a white picture the veil leaves the header ink 3:1 or more (title and arrow), and is gone below the header', (tester) async {
        install(id, dark);
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final key = GlobalKey();
        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(400, 900),
            builder: (_, __) => MaterialApp(
              home: RepaintBoundary(
                key: key,
                child: const Stack(
                  children: [
                    Positioned.fill(child: ColoredBox(color: white)),
                    Align(alignment: Alignment.topCenter, child: RankHeaderScrim()),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final solid = RankHeaderScrim.solidHeight(tester.element(find.byType(RankHeaderScrim)));
        final picture = (await tester.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          return (image.width, (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!);
        }))!;
        for (final y in [1, 30, 80, 120, solid.floor() - 2]) {
          final seen = pixel(picture.$2, picture.$1, 200, y);
          expect(
            ColorManager.contrastRatio(AppRole.fixedDarkText, seen),
            greaterThanOrEqualTo(3.0),
            reason: 'at y=$y the white ink is on $seen (a white picture under the veil)',
          );
        }
        expect(pixel(picture.$2, picture.$1, 200, 330), white, reason: 'below the header the picture is as it was');
      });
    }
  }

  // The screens: what the veil has to cover is read off the drawn rows.
  late RankingServerAdapter server;

  setUp(() async {
    server = RankingServerAdapter()
      ..topUsers = {
        'sender': ['', '', ''],
        'receiver': ['', '', ''],
        'room': ['', '', ''],
        'top_cp': <dynamic>[],
        'top_gamer': <dynamic>[],
      };
    await di.reset();
    di.registerSingleton<DioFactory>(RankingDioFactory(Dio()..httpClientAdapter = server));
    Places.clear();
    RankingModule().registerDependencies(di);
  });

  tearDown(() async {
    await di.reset();
    Places.clear();
  });

  for (final skin in ['new']) {
    testWidgets('$skin skin: one veil under the picture, solid over the title, the back arrow, the tab row and the period pills', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(400, 900),
          builder: (_, __) => MaterialApp(
            home: const RankScreen(initialIndex: 1),
          ),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(tester.takeException(), isNull);
      expect(find.byType(RankHeaderScrim), findsOneWidget);

      final solid = RankHeaderScrim.solidHeight(tester.element(find.byType(RankHeaderScrim)));
      final veil = tester.getRect(find.byType(RankHeaderScrim));
      expect(veil.top, 0, reason: 'the veil starts at the top of the screen, under the status bar too');
      expect(veil.width, 400);

      final rows = <String, Finder>{
        'title': find.text('Ranking'),
        'back arrow': find.byType(BackChevron),
        'tab row': find.byType(TopTabBar),
        'period pills': find.byType(RankPeriods).first,
      };
      for (final r in rows.entries) {
        expect(r.value, findsWidgets, reason: '${r.key} is on the screen');
        final rect = tester.getRect(r.value.first);
        expect(rect.top, greaterThanOrEqualTo(0), reason: r.key);
        expect(rect.bottom, lessThanOrEqualTo(solid), reason: '${r.key} (bottom ${rect.bottom}) is inside the solid part of the veil ($solid)');
      }
      expect(tester.widget<Text>(find.text('Ranking')).style!.color, AppRole.fixedDarkText, reason: 'the title is the solid white ink');
    });
  }
}
