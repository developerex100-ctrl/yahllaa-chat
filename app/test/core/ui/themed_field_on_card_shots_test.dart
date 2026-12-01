import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';

import 'conversation_kit_helpers.dart';
import 'identity_roles.dart';

/// Not a regression test: a SCREENSHOT TOOL for the themed field (a plain `TextField`, the one that takes its edge from the app theme) on
/// the page, on a card and inside a dialog, idle, filled and focused, in the light look, the dark look and a buyer's purple. Does nothing
/// unless FIELD_SHOTS_DIR is set; writes <FIELD_SHOTS_TAG>_light.png / _dark.png / _purple.png (tag: before / after the theme change) and, for the
/// identities that have a pale brand colour (the light look with the roles the server computes for it), _yellow.png / _pastel.png / _white.png.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

class _Screen extends StatelessWidget {
  const _Screen();

  Widget _caption(String text) => Padding(
        padding: EdgeInsets.fromLTRB(4.w, 14.h, 4.w, 6.h),
        child: Text(text, style: TextStyle(fontSize: 12.sp, color: AppRole.textSecondary)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorManager.scaffoldBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _caption('على الصفحة'),
            const TextField(decoration: InputDecoration(hintText: 'اكتب كود الدعوة')),
            _caption('على كارت: فاضي، مكتوب، ومركّز عليه'),
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(color: AppRole.surface, borderRadius: BorderRadius.circular(16.r)),
              child: Column(children: [
                const TextField(decoration: InputDecoration(hintText: 'اكتب كود الدعوة')),
                SizedBox(height: 12.h),
                TextField(controller: TextEditingController(text: 'AB12CD'), decoration: const InputDecoration(hintText: 'اكتب كود الدعوة')),
                SizedBox(height: 12.h),
                const TextField(autofocus: true, decoration: InputDecoration(hintText: 'اكتب كود الدعوة')),
              ]),
            ),
            _caption('في حوار'),
            AlertDialog(
              title: const Text('لديك كود دعوة؟'),
              content: const TextField(decoration: InputDecoration(hintText: 'اكتب كود الدعوة')),
              actions: [TextButton(onPressed: () {}, child: const Text('إلغاء')), TextButton(onPressed: () {}, child: const Text('تأكيد'))],
            ),
          ]),
        ),
      ),
    );
  }
}

void main() {
  final out = Platform.environment['FIELD_SHOTS_DIR'];
  final tag = Platform.environment['FIELD_SHOTS_TAG'] ?? 'shot';
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
  });

  Future<void> shoot(WidgetTester tester, String look) async {
    addTearDown(() => AppThemeMode.setForTest(null));
    if (look == 'purple') PanelColors.install({'light': purpleBrand});
    final identity = loadIdentities()[look];
    if (identity != null) PanelColors.install({'light': identity['light'], 'dark': identity['dark']});
    AppThemeMode.setForTest(look == 'dark' ? ThemeChoice.dark : ThemeChoice.light);
    tester.view.physicalSize = const Size(375, 760) * 2;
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
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 2);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File('$out/${tag}_$look.png').writeAsBytesSync(bytes.buffer.asUint8List());
    });
  }

  testWidgets('shot: light look', (tester) async {
    if (!enabled) return;
    await shoot(tester, 'light');
  });

  testWidgets('shot: dark look', (tester) async {
    if (!enabled) return;
    await shoot(tester, 'dark');
  });

  testWidgets('shot: light look with a purple buyer colour', (tester) async {
    if (!enabled) return;
    await shoot(tester, 'purple');
  });

  for (final identity in ['yellow', 'pastel', 'white']) {
    testWidgets('shot: light look with a $identity buyer colour', (tester) async {
      if (!enabled) return;
      await shoot(tester, identity);
    });
  }
}
