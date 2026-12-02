import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/theme_images.dart';
import 'package:general/src/core/index.dart' show AppThemeMode, ThemeChoice;
import 'package:general/src/features/room/home_looks/shared/theme_image_layer.dart';
import 'package:hive/hive.dart';

/// The picture that comes with a theme: with the mode `header` it is a band over the top of the home (the header height of the named looks), with `background` it fills the page, with `none`, a theme
/// that has no picture for the look in force or no theme at all the home is drawn exactly as it was; the page is always over it, in the look in force (light or dark).
void main() {
  late Directory tmp;
  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_theme_image');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });
  setUp(() => AppThemeMode.setForTest(ThemeChoice.light));
  tearDown(() {
    AppThemeMode.setForTest(null);
    Look.reset();
    ThemeImages.reset();
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => const MaterialApp(home: Scaffold(body: ThemeImageLayer(child: SizedBox.expand(key: ValueKey('page'))))),
    ));
    await tester.pump();
  }

  final both = {'header_image': {'light': 'https://x/light.png', 'dark': 'https://x/dark.png'}};

  testWidgets('none, no picture, or no theme: nothing is drawn under the page', (tester) async {
    ThemeImages.apply(both);
    await pump(tester);
    expect(find.byKey(const ValueKey('theme_image_header')), findsNothing, reason: 'no look chosen');
    Look.apply({roomsHeaderImagePoint: 'none'});
    await tester.pump();
    expect(find.byKey(const ValueKey('theme_image_header')), findsNothing);
    ThemeImages.reset();
    Look.apply({roomsHeaderImagePoint: roomsHeaderImageHeader});
    await tester.pump();
    expect(find.byKey(const ValueKey('theme_image_header')), findsNothing, reason: 'the look asks for a picture but the theme has none');
  });

  testWidgets('header: a band over the top 0.62 of the width tall, the page over it', (tester) async {
    ThemeImages.apply(both);
    Look.apply({roomsHeaderImagePoint: roomsHeaderImageHeader});
    await pump(tester);
    final band = tester.getRect(find.byKey(const ValueKey('theme_image_header')));
    expect(band.top, 0);
    expect(band.width, 390);
    expect(band.height, closeTo(390 * 0.62, 0.5));
    expect(find.byKey(const ValueKey('theme_image_background')), findsNothing);
    expect(find.byKey(const ValueKey('page')), findsOneWidget);
  });

  testWidgets('background: it fills the page', (tester) async {
    ThemeImages.apply(both);
    Look.apply({roomsHeaderImagePoint: roomsHeaderImageBackground});
    await pump(tester);
    expect(tester.getSize(find.byKey(const ValueKey('theme_image_background'))), const Size(390, 844));
    expect(find.byKey(const ValueKey('theme_image_header')), findsNothing);
  });

  testWidgets('the look in force picks the picture: dark with a dark picture draws it, dark with only a light one draws none', (tester) async {
    Look.apply({roomsHeaderImagePoint: roomsHeaderImageHeader});
    ThemeImages.apply({'header_image': {'light': 'https://x/light.png'}});
    AppThemeMode.setForTest(ThemeChoice.dark);
    await pump(tester);
    expect(find.byKey(const ValueKey('theme_image_header')), findsNothing, reason: 'no dark picture: the dark home keeps its colours');
    ThemeImages.apply(both);
    await tester.pump();
    expect(find.byKey(const ValueKey('theme_image_header')), findsOneWidget);
  });
}
