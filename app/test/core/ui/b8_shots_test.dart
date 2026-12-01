// Not a regression test: a SCREENSHOT TOOL. Draws the paperclip menu (open over a conversation) and a bubble with its ticks.
// Does nothing unless PC_SHOTS_DIR is set.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';

void main() {
  final dir = Platform.environment['PC_SHOTS_DIR'];
  tearDown(() => AppThemeMode.setForTest(null));

  for (final mode in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('paperclip shot ${mode.name}', (tester) async {
      AppThemeMode.setForTest(mode);
      tester.view.physicalSize = const Size(375, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      final anchor = GlobalKey<AppAttachAnchorState>();
      await tester.pumpWidget(RepaintBoundary(key: key, child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
              backgroundColor: ColorManager.background,
              body: Column(children: [
                const SizedBox(height: 40),
                AppMessageShell(mine: false, time: '10:46', child: const Text('hello')),
                const SizedBox(height: 12),
                AppMessageShell(mine: true, time: '10:47', status: AppMessageStatus.read, child: const Text('hi there')),
                const Spacer(),
                AppAttachAnchor(
                  key: anchor,
                  items: [
                    AppAttachItem(icon: Icons.photo, label: 'Photos', onTap: () {}),
                    AppAttachItem(icon: Icons.insert_drive_file, label: 'Document', onTap: () {}),
                  ],
                  builder: (context, toggle) => IconButton(icon: const Icon(Icons.attach_file), onPressed: toggle),
                ),
                const SizedBox(height: 24),
              ]),
          ),
        ),
      )));
      anchor.currentState!.toggle();
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        Directory(dir!).createSync(recursive: true);
        File('$dir/paperclip_${mode.name}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }, skip: dir == null);
  }
}
