import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/core/ui/ui.dart';

/// Not a regression test: a SCREENSHOT TOOL for the sent-message shell (time, ticks, read tick) and the
/// composer. Does nothing unless TICKS_SHOTS_DIR is set; writes private_light / private_dark / group_light.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

void main() {
  final out = Platform.environment['TICKS_SHOTS_DIR'];
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
  });

  Future<void> shoot(WidgetTester tester, String name, ThemeChoice look, {required bool group}) async {
    AppThemeMode.setForTest(look);
    tester.view.physicalSize = const Size(375, 640) * 2.75;
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    final c = TextEditingController();
    Widget row(Widget w) => Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 4), child: w);
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'AppFont', brightness: look == ThemeChoice.dark ? Brightness.dark : Brightness.light),
          builder: (ctx, w) => Directionality(textDirection: group ? TextDirection.rtl : TextDirection.ltr, child: w!),
          home: Scaffold(
            body: SafeArea(
              child: Column(children: [
                const SizedBox(height: 12),
                row(AppMessageShell(mine: false, time: '10:28', child: Text(group ? 'مرحبا بالجميع' : 'Hi, are you there?'))),
                row(AppMessageShell(mine: true, time: '10:29', status: AppMessageStatus.sending, child: Text(group ? 'أرسل الآن' : 'Sending'))),
                row(AppMessageShell(mine: true, time: '10:29', status: AppMessageStatus.sent, child: Text(group ? 'تم الإرسال' : 'Sent'))),
                row(AppMessageShell(mine: true, time: '10:30', status: AppMessageStatus.delivered, child: Text(group ? 'وصلت' : 'Delivered'))),
                row(AppMessageShell(mine: true, time: '10:30', status: AppMessageStatus.read, child: Text(group ? 'اتقرت' : 'Read'))),
                row(AppMessageShell(mine: true, time: '10:31', status: AppMessageStatus.failed, child: Text(group ? 'فشلت' : 'Failed'))),
                const Spacer(),
                AppComposerBar(controller: c, hint: group ? 'اكتب رسالة' : 'Message', onSend: () {}, onMic: () {}, onCamera: () {}, onAttach: () {}),
              ]),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 1);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File('$out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
    });
  }

  testWidgets('shots', (tester) async {
    if (!enabled) return;
    await shoot(tester, 'private_light', ThemeChoice.light, group: false);
    await shoot(tester, 'private_dark', ThemeChoice.dark, group: false);
    await shoot(tester, 'group_light', ThemeChoice.light, group: true);
    await shoot(tester, 'private_dark_ar', ThemeChoice.dark, group: true);
  });
}
