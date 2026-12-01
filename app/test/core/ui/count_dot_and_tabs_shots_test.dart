import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';

import 'identity_roles.dart';

/// Not a regression test: a SCREENSHOT TOOL for the count pill (`AppCountDot`: on an icon, alone and in a list row) and the idle tabs of a header tab
/// bar, rendered with LightTheme.theme for identities of the panel (the app's green, a red, a yellow on cream, a pastel green, a white) in the light and
/// the dark look. Does nothing unless DOT_SHOTS_DIR is set; writes <DOT_SHOTS_TAG>_<identity>_<look>.png (tag: before / after the change) and, beside each,
/// a .txt with the contrast of the number on the pill and of the idle tab on the page, as they are on the screen.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

String _hex(Color c) => '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

class _Screen extends StatelessWidget {
  const _Screen();

  Widget _caption(BuildContext context, String text) => Padding(
        padding: EdgeInsets.fromLTRB(4.w, 14.h, 4.w, 6.h),
        child: Text(text, style: TextStyle(fontSize: 12.sp, color: AppRole.textSecondary)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorManager.scaffoldBg,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _caption(context, 'count pill: on an icon, alone, 99+'),
            Row(children: [
              Stack(clipBehavior: Clip.none, children: [
                Icon(Icons.person_add_alt_1, size: 32.w, color: ColorManager.iconColor),
                const PositionedDirectional(top: -6, end: -8, child: AppCountDot(count: 4)),
              ]),
              SizedBox(width: 28.w),
              const AppCountDot(count: 12),
              SizedBox(width: 16.w),
              const AppCountDot(count: 120),
            ]),
            _caption(context, 'in a list row'),
            const AppCard(
              child: Column(children: [
                AppUserRow(name: 'Omar', trailing: AppCountDot(count: 4)),
                AppDivider(),
                AppUserRow(name: 'Sara', trailing: AppCountDot(count: 9)),
              ]),
            ),
            _caption(context, 'idle tabs (the second and third)'),
            DefaultTabController(
              length: 3,
              child: AppHeaderTabBar(
                color: AppRole.textPrimary,
                tabs: const [AppHeaderTab(label: 'Rooms'), AppHeaderTab(label: 'Friends'), AppHeaderTab(label: 'Unread')],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

void main() {
  final out = Platform.environment['DOT_SHOTS_DIR'];
  final tag = Platform.environment['DOT_SHOTS_TAG'] ?? 'shot';
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
  });

  const shots = <(String, ThemeChoice)>[
    ('default', ThemeChoice.light),
    ('default', ThemeChoice.dark),
    ('red', ThemeChoice.light),
    ('red', ThemeChoice.dark),
    ('yellow_cream', ThemeChoice.light),
    ('yellow_cream', ThemeChoice.dark),
    ('pastel', ThemeChoice.light),
    ('white', ThemeChoice.light),
  ];

  for (final (identity, look) in shots) {
    testWidgets('shot: count pill and idle tabs, $identity, ${look.name}', (tester) async {
      if (!enabled) return;
      addTearDown(() => AppThemeMode.setForTest(null));
      final roles = loadIdentities()[identity]!;
      PanelColors.install({'light': roles['light'], 'dark': roles['dark']});
      AppThemeMode.setForTest(look);
      tester.view.physicalSize = const Size(375, 330) * 2;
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
            home: const _Screen(),
          ),
        ),
      ));
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      final dot = tester.widget<Container>(find.descendant(of: find.byType(AppCountDot), matching: find.byType(Container)).first);
      final fill = (dot.decoration! as BoxDecoration).color!;
      final ink = tester.widget<Text>(find.text('12')).style!.color!;
      final idle = tester.widget<TabBar>(find.byType(TabBar)).unselectedLabelStyle!.color!;
      final page = ColorManager.scaffoldBg;
      final onPage = Color.alphaBlend(idle, page);
      final text = 'pill ${_hex(fill)} number ${_hex(ink)} = ${ColorManager.contrastRatio(ink, fill).toStringAsFixed(2)}:1\n'
          'idle tab ${_hex(onPage)} on the page ${_hex(page)} = ${ColorManager.contrastRatio(onPage, page).toStringAsFixed(2)}:1\n';
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 2);
        final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
        File('$out/${tag}_${identity}_${look.name}.png').writeAsBytesSync(bytes.buffer.asUint8List());
        File('$out/${tag}_${identity}_${look.name}.txt').writeAsStringSync(text);
      });
    });
  }
}
