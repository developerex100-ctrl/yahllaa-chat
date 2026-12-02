import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/user_fields.dart';
import 'package:general/src/core/entities/user_entity.dart';
import 'package:general/src/core/ui/app_image_viewer.dart';
import 'package:general/src/features/profile/presentation/profile/view/page/user_profile/widget/user_images_carousel.dart';
import 'package:hive/hive.dart';

/// A tap on a cover opens the kit's [AppImageViewer] (no bar of its own, dots for the set, a tap beside the picture closes),
/// at the cover that was tapped.
///
/// Mutation: open the old bottom-sheet viewer again from `UserImagesCarousel` and the first expect fails.
void main() {
  late Directory tmp;
  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('cover_viewer_kit_test');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold the box file for a moment.
    }
  });

  testWidgets(
    'a tap on a cover opens the kit viewer with the dots and a tap beside the picture closes it',
    (t) async {
      const user = UserEntity(
        id: 7,
        extras: UserExtras({
          'multi_images': [
            {'id': 1, 'img': 'http://localhost/a.png'},
            {'id': 2, 'img': 'http://localhost/b.png'},
          ],
        }),
      );
      await t.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(375, 812),
          builder:
              (_, __) => const MaterialApp(
                home: Scaffold(
                  body: SizedBox(
                    height: 300,
                    child: UserImagesCarousel(userData: user),
                  ),
                ),
              ),
        ),
      );
      await t.tap(find.byType(InkWell).first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(AppImageViewer), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
      expect(
        find.byKey(const ValueKey('app_image_viewer_dots')),
        findsOneWidget,
      );
      await t.tapAt(const Offset(5, 590));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(AppImageViewer), findsNothing);
      // the carousel auto-plays: stop its timer before the test ends
      await t.pumpWidget(const SizedBox());
    },
  );
}
