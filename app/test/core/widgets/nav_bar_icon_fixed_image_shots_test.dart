import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:general/src/core/widgets/nav_bar_icon.dart';

/// Not a regression test: a SCREENSHOT TOOL. Does nothing unless NAV_SHOTS_DIR is set.
void main() {
  final out = Platform.environment['NAV_SHOTS_DIR'];
  TestWidgetsFlutterBinding.ensureInitialized();
  if (out == null || out.isEmpty) return;

  for (final dark in [false, true]) {
    testWidgets(dark ? 'dark' : 'light', (t) async {
      t.view.physicalSize = const Size(390 * 3, 120 * 3);
      t.view.devicePixelRatio = 3.0;
      addTearDown(t.view.reset);
      final key = GlobalKey();
      final bg = dark ? const Color(0xFF14161C) : Colors.white;
      await t.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          home: RepaintBoundary(
            key: key,
            child: Container(
              color: bg,
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (var i = 0; i < 4; i++)
                    NavBarIcon(
                      tabIndex: 10 + i,
                      isSelected: i == 1,
                      size: 44,
                      fixedImageAsset: 'lib/src/features/layout/assets/icons/profile.webp',
                    ),
                ],
              ),
            ),
          ),
        ),
      ));
      await t.pump();
      await t.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        await t.pump();
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory(out).createSync(recursive: true);
        File('$out/${dark ? 'dark' : 'light'}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}
