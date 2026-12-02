import 'dart:io';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show ImageViewWidget;
import 'package:general/src/features/room/presentation/room_look_previews.dart';

Widget _build(String kind, Map<String, Object?> item) {
  final build = roomLookPreviews
      .firstWhere((e) => e.id == kind)
      .get<Widget Function(BuildContext, Map<String, Object?>)>('build')!;
  return ScreenUtilInit(
    designSize: const Size(375, 812),
    child: MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: 200, child: Builder(builder: (c) => build(c, item)))))),
  );
}

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('scene').path));
  tearDown(Places.clear);

  testWidgets('backdrop: a 3:4 stage with the eight empty seats of the room', (tester) async {
    await tester.pumpWidget(_build('backdrop', {'image': ''}));
    final box = tester.getSize(find.byType(AspectRatio).first);
    expect(box.width / box.height, closeTo(3 / 4, 0.001));
    expect(find.byType(ClipRRect), findsNWidgets(1), reason: 'the stage only: no seat has a picture');
    expect(find.byType(DecoratedBox), findsAtLeastNWidgets(8));
  });

  testWidgets('seat_shape: the open picture on six seats, the locked one on the last two', (tester) async {
    await tester.pumpWidget(_build('seat_shape', {'image': 'https://x/open.png', 'svg': 'https://x/lock.png'}));
    expect(find.byType(ClipRRect), findsNWidgets(9), reason: 'the stage and the eight seats');
    final urls = tester.widgetList<ImageViewWidget>(find.byType(ImageViewWidget)).map((w) => w.url).toList();
    expect(urls.where((u) => u == 'https://x/lock.png'), hasLength(2), reason: 'the last two seats are the locked ones');
    expect(urls.where((u) => u == 'https://x/open.png'), hasLength(6));
  });
}
