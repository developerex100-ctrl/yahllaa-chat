import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';

/// Not a regression test: a SCREENSHOT TOOL for the buttons of the kit with the danger button measured, rendered with LightTheme.theme in
/// the light and the dark look. Does nothing unless DANGER_SHOTS_DIR is set; writes <DANGER_SHOTS_TAG>_light.png / _dark.png and, beside
/// each, a .txt with the fill and the label of the danger button as they are on the screen and the contrast between them.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

String _hex(Color c) => '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

class _Screen extends StatelessWidget {
  const _Screen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorManager.scaffoldBg,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(16.w),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisAlignment: MainAxisAlignment.center, children: [
            AppButton(label: 'حفظ', onPressed: () {}),
            SizedBox(height: 12.h),
            AppButton(label: 'إلغاء', variant: AppButtonVariant.secondary, onPressed: () {}),
            SizedBox(height: 12.h),
            AppButton(label: 'حذف الحساب', variant: AppButtonVariant.danger, onPressed: () {}),
            SizedBox(height: 12.h),
            AppButton(label: 'تخطي', variant: AppButtonVariant.ghost, onPressed: () {}),
            SizedBox(height: 24.h),
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(color: AppRole.surface, borderRadius: BorderRadius.circular(16.r)),
              child: Row(children: [
                Expanded(child: AppButton(label: 'إلغاء', variant: AppButtonVariant.secondary, size: AppButtonSize.sm, onPressed: () {})),
                SizedBox(width: 12.w),
                Expanded(child: AppButton(label: 'حذف', variant: AppButtonVariant.danger, size: AppButtonSize.sm, onPressed: () {})),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

void main() {
  final out = Platform.environment['DANGER_SHOTS_DIR'];
  final tag = Platform.environment['DANGER_SHOTS_TAG'] ?? 'shot';
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
  });

  Future<void> shoot(WidgetTester tester, ThemeChoice look) async {
    addTearDown(() => AppThemeMode.setForTest(null));
    AppThemeMode.setForTest(look);
    tester.view.physicalSize = const Size(375, 520) * 2;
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
          builder: (ctx, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const _Screen(),
        ),
      ),
    ));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    final name = look == ThemeChoice.dark ? 'dark' : 'light';
    final danger = find.widgetWithText(AppButton, 'حذف الحساب');
    final fill = tester.widget<Material>(find.descendant(of: danger, matching: find.byType(Material)).first).color!;
    final label = tester.widget<Text>(find.descendant(of: danger, matching: find.text('حذف الحساب'))).style!.color!;
    final ratio = ColorManager.contrastRatio(fill, label);
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 2);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File('$out/${tag}_$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
      File('$out/${tag}_$name.txt').writeAsStringSync('fill=${_hex(fill)} label=${_hex(label)} ratio=${ratio.toStringAsFixed(2)}\n');
    });
  }

  testWidgets('shot: light look', (tester) async {
    if (!enabled) return;
    await shoot(tester, ThemeChoice.light);
  });

  testWidgets('shot: dark look', (tester) async {
    if (!enabled) return;
    await shoot(tester, ThemeChoice.dark);
  });
}
