import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';

/// Not a regression test: a SCREENSHOT TOOL for the arrows of the kit in Arabic (RTL) and English (LTR): the back chevron of the bar, the
/// chevron at the end of a menu row, and the hint of the voice recorder, rendered with LightTheme.theme. Does nothing unless
/// ARROW_SHOTS_DIR is set; writes <ARROW_SHOTS_TAG>_rtl_light.png / _rtl_dark.png / _ltr_light.png (tag: before / after the fix).
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

class _Screen extends StatelessWidget {
  const _Screen({required this.rtl});

  final bool rtl;

  @override
  Widget build(BuildContext context) {
    String t(String ar, String en) => rtl ? ar : en;
    return Scaffold(
      backgroundColor: ColorManager.scaffoldBg,
      appBar: AppBarWidget(title: t('الإعدادات', 'Settings')),
      body: Column(children: [
        SizedBox(height: 12.h),
        AppListRow(icon: Icons.notifications_none, title: t('الإشعارات', 'Notifications'), subtitle: t('الصوت والتنبيهات', 'Sound and alerts'), onTap: () {}),
        AppListRow(icon: Icons.lock_outline, title: t('الخصوصية', 'Privacy'), subtitle: t('من يرى ملفي', 'Who sees my profile'), onTap: () {}),
        AppListRow(icon: Icons.language, title: t('اللغة', 'Language'), value: t('العربية', 'English'), onTap: () {}),
        SizedBox(height: 24.h),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          child: AppRecordSlideBar(elapsed: const Duration(seconds: 3), slideLabel: t('اسحب للإلغاء', 'Slide to cancel')),
        ),
      ]),
    );
  }
}

void main() {
  final out = Platform.environment['ARROW_SHOTS_DIR'];
  final tag = Platform.environment['ARROW_SHOTS_TAG'] ?? 'shot';
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
  });

  Future<void> shoot(WidgetTester tester, {required bool rtl, required ThemeChoice look}) async {
    addTearDown(() => AppThemeMode.setForTest(null));
    AppThemeMode.setForTest(look);
    tester.view.physicalSize = const Size(375, 430) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: LightTheme.theme,
          builder: (ctx, w) => Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: w!),
          home: _Screen(rtl: rtl),
        ),
      ),
    ));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 2);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File('$out/${tag}_${rtl ? 'rtl' : 'ltr'}_${look == ThemeChoice.dark ? 'dark' : 'light'}.png').writeAsBytesSync(bytes.buffer.asUint8List());
    });
  }

  testWidgets('shot: Arabic, light look', (tester) async {
    if (!enabled) return;
    await shoot(tester, rtl: true, look: ThemeChoice.light);
  });

  testWidgets('shot: Arabic, dark look', (tester) async {
    if (!enabled) return;
    await shoot(tester, rtl: true, look: ThemeChoice.dark);
  });

  testWidgets('shot: English, light look', (tester) async {
    if (!enabled) return;
    await shoot(tester, rtl: false, look: ThemeChoice.light);
  });
}
