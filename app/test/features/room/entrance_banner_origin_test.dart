import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/animated_media/widgets/cache_video_widget.dart';
import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/features/room/engine/entrance_banner_view.dart';
import 'package:hive/hive.dart';

/// The room's entrance banner honours the animation origin check (split out of
/// asset_origin_test, which now tests only the base players).
void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('ao').path));
  setUp(() => EndPoints.setStorageBaseUrl('https://cdn.example/files/'));

  Widget host(Widget child) => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
      );

  testWidgets('an entrance video: foreign host refused, our host played',
      (tester) async {
    Future<void> banner(String url) => tester.pumpWidget(host(
        EntranceBannerView(url: url, name: 'x', width: 300, height: 40)));
    await banner('https://evil.example/w.mp4');
    expect(find.byType(CacheVideoWidget), findsNothing);
    await banner('https://cdn.example/files/w.mp4');
    expect(find.byType(CacheVideoWidget), findsOneWidget);
  });
}
