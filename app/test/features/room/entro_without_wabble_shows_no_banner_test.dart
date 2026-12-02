// A user with no wabble must not get a grey stand-in bar with a
// default person icon; the chat line already says they entered. A user with a
// playable wabble still gets the banner.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:general/src/features/animated_media/entro_signal.dart';
import 'package:general/src/features/room/engine/show_entro_widget.dart';

Widget _host(Map<String, dynamic> data) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(body: ShowEntroWidget(userIntroData: data)),
      ),
    );

Map<String, dynamic> _payload(String? image) => {
      'wappelImage': image,
      'wappelType': '',
      'user_name_intro': 'Sara',
      'user_image_intro': '',
    };

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('entro').path));

  for (final image in <String?>[null, '', 'https://c/w.rar', 'https://c/w']) {
    testWidgets('no playable wabble ($image): no banner, signal cleared',
        (tester) async {
      final data = _payload(image);
      EntroSignal.showEntro.value = data;
      await tester.pumpWidget(_host(data));
      await tester.pump();
      expect(find.byType(EntranceBannerView), findsNothing);
      expect(EntroSignal.showEntro.value, isNull);
    });
  }

  testWidgets('a PNG wabble still shows the banner', (tester) async {
    final data = _payload('https://c/w.png');
    EntroSignal.showEntro.value = data;
    await tester.runAsync(() async {
      await tester.pumpWidget(_host(data));
    });
    await tester.pump();
    expect(find.byType(EntranceBannerView), findsOneWidget);
    expect(EntroSignal.showEntro.value, same(data));
    await tester.pumpWidget(const SizedBox());
    EntroSignal.showEntro.value = null;
  });
}
