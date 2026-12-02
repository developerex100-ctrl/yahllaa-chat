// The picture of a link card is drawn from the server's stored JPEG, and a card whose picture cannot be loaded closes its box.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/cache/image_cache_manager.dart';
import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/features/chats/common/link_preview.dart';
import 'package:general/src/features/chats/presentation/link_preview_widgets.dart';
import 'package:hive/hive.dart';

// a 1x1 PNG
final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');

const _withPicture = LinkPreview(
  url: 'https://youtu.be/x',
  title: 'A title',
  domain: 'youtu.be',
  image: 'chat/link-previews/d3/picture-ok.jpg',
);

const _lostPicture = LinkPreview(
  url: 'https://youtu.be/y',
  title: 'Another title',
  domain: 'youtu.be',
  image: 'chat/link-previews/d3/picture-lost.jpg',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('link_picture');
    final docs = Directory('${tmp.path}/docs')..createSync();
    Hive.init('${tmp.path}/hive');
    EndPoints.androidPath = docs.path;
    EndPoints.iosPath = docs.path;
    EndPoints.setStorageBaseUrl('https://cdn.invalid/storage/');
    final cache = AssetCacheManager();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final local = File('${tmp.path}/ok.png')..writeAsBytesSync(_png);
    await cache.keepLocalFile('https://cdn.invalid/storage/${_withPicture.image}', local);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold the box file for a moment.
    }
  });

  Future<void> pumpCard(WidgetTester tester, LinkPreview card) async {
    tester.view.physicalSize = const Size(375, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: Center(child: ChatLinkCard(preview: card)))),
    ));
  }

  bool paintsAPicture(WidgetTester tester) => tester
      .widgetList<DecoratedBox>(find.descendant(of: find.byKey(const ValueKey('link_card_image')), matching: find.byType(DecoratedBox)))
      .any((box) => box.decoration is BoxDecoration && (box.decoration as BoxDecoration).image != null);

  testWidgets('a card with a stored picture paints it', (tester) async {
    await pumpCard(tester, _withPicture);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const ValueKey('link_card_image')), findsOneWidget);
    expect(paintsAPicture(tester), isTrue, reason: 'the picture box is not empty');
  });

  testWidgets('a card whose picture cannot be loaded has no empty box', (tester) async {
    await pumpCard(tester, _lostPicture);
    // two retries after the first failure (0.8 s and 1.6 s), then the card closes the box
    for (var i = 0; i < 80 && find.byKey(const ValueKey('link_card_image')).evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pump(const Duration(milliseconds: 250));
    }

    expect(find.byKey(const ValueKey('link_card_image')), findsNothing);
    expect(find.byKey(const ValueKey('link_card_title')), findsOneWidget);
  });
}
