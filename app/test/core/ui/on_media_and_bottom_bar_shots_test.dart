import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/nav_tab.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/layout/view/layout_page.dart';

import 'identity_roles.dart';

/// Not a regression test: a SCREENSHOT TOOL for AppTabKind.onMedia (over a light and a dark frame, as AppTabBar and as the header) and for the layout bottom bar
/// with a 40 inset under it, in the light and dark look, English and Arabic. Does nothing unless ONMEDIA_SHOTS_DIR is set.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

NavTab _tab(String id, int order, String label, IconData icon) => NavTab(
      id: id,
      order: order,
      labelKey: label,
      pageBuilder: (_) => const SizedBox(),
      iconBuilder: (_, {required active}) => Icon(icon, size: 28, color: active ? AppRole.accent : AppRole.textSecondary),
    );

void main() {
  final out = Platform.environment['ONMEDIA_SHOTS_DIR'];
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
  });

  final identity = loadIdentities().entries.firstWhere((e) => e.key == 'default');
  for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
    for (final rtl in [false, true]) {
      testWidgets('shot: ${look.name} ${rtl ? 'ar' : 'en'}', (tester) async {
        if (!enabled) return;
        addTearDown(() => AppThemeMode.setForTest(null));
        PanelColors.install({'light': identity.value['light'], 'dark': identity.value['dark']});
        AppThemeMode.setForTest(look);
        tester.view.physicalSize = const Size(375, 812) * 2;
        tester.view.devicePixelRatio = 2;
        tester.view.padding = const FakeViewPadding(bottom: 40 * 2);
        addTearDown(tester.view.reset);
        addTearDown(tester.view.resetPadding);
        final key = GlobalKey();
        final labels = rtl ? ['أتابعهم', 'لك'] : ['Following', 'For you'];
        final nav = rtl ? ['أنا', 'دردشة', 'الفيديوهات'] : ['Me', 'Chat', 'Videos'];
        for (final (name, bg) in const [('white', Color(0xFFF4F4F4)), ('black', Color(0xFF0A0A0A)), ('sand', Color(0xFFE0A060)), ('blue', Color(0xFF204060))]) {
          Widget tabs() => DefaultTabController(
                length: 2,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  AppTabBar(kind: AppTabKind.onMedia, isScrollable: true, labels: labels),
                  AppHeaderTabBar(kind: AppTabKind.onMedia, tabs: [for (final l in labels) AppHeaderTab(label: l)]),
                ]),
              );
          await tester.pumpWidget(RepaintBoundary(
            key: key,
            child: ScreenUtilInit(
              designSize: const Size(375, 812),
              builder: (_, __) => MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: LightTheme.theme,
                builder: (c, w) => Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: w!),
                home: LayoutShellScaffold(
                  tabs: [_tab('a', 0, nav[0], Icons.person), _tab('b', 1, nav[1], Icons.chat), _tab('c', 2, nav[2], Icons.play_circle)],
                  index: 2,
                  onTap: (_) {},
                  body: Stack(children: [
                    Positioned.fill(child: ColoredBox(color: bg)),
                    Padding(padding: const EdgeInsets.only(top: 44), child: Align(alignment: Alignment.topCenter, child: tabs())),
                  ]),
                ),
              ),
            ),
          ));
          await tester.pump(const Duration(milliseconds: 300));
          await tester.runAsync(() async {
            final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final img = await boundary.toImage(pixelRatio: 2);
            final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
            File('$out/onmedia_${look.name}_${rtl ? 'ar' : 'en'}_$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
          });
        }
      });
    }
  }
}
