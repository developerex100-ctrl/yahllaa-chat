import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';

import 'identity_roles.dart';

/// Not a regression test: a SCREENSHOT TOOL for the kit switch (off, on, disabled, on the page and on a card) and the tabs that are not selected (the
/// underline bar, the pill bar, the header bar) and the other lines of the kit (ring, radio, progress), for the eight identities of the panel in the light and the dark look, rendered with LightTheme.theme. Does nothing
/// unless SWITCH_SHOTS_DIR is set; writes <SWITCH_SHOTS_TAG>_<identity>_<look>.png (tag: before / after the change) and, beside each, a .txt with the
/// contrast of the on track and of the thumb, and of the idle tabs, as they are on the screen.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

String _hex(Color c) => '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

class _Screen extends StatelessWidget {
  const _Screen();

  Widget _row(BuildContext context, String label, Widget on) => Padding(
        padding: EdgeInsets.symmetric(vertical: 2.h),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 13.sp, color: AppRole.textPrimary))),
          on,
        ]),
      );

  Widget _switches(BuildContext context) => Column(children: [
        _row(context, 'on', AppSwitch(value: true, onChanged: (_) {})),
        _row(context, 'off', AppSwitch(value: false, onChanged: (_) {})),
        _row(context, 'on, disabled', const AppSwitch(value: true, onChanged: null)),
        _row(context, 'off, disabled', const AppSwitch(value: false, onChanged: null)),
      ]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorManager.scaffoldBg,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('on the page', style: TextStyle(fontSize: 12.sp, color: AppRole.textSecondary)),
            _switches(context),
            SizedBox(height: 8.h),
            Text('on a card', style: TextStyle(fontSize: 12.sp, color: AppRole.textSecondary)),
            AppCard(child: _switches(context)),
            SizedBox(height: 8.h),
            Text('tabs: underline bar, header bar (the second and third are not selected)', style: TextStyle(fontSize: 12.sp, color: AppRole.textSecondary)),
            const DefaultTabController(length: 3, child: AppTabBar(labels: ['Rooms', 'Friends', 'Unread'])),
            SizedBox(height: 6.h),
            const DefaultTabController(length: 3, child: AppTabBar(kind: AppTabKind.pill, labels: ['Rooms', 'Friends', 'Unread'])),
            DefaultTabController(
              length: 3,
              child: AppHeaderTabBar(
                tabs: const [AppHeaderTab(label: 'Rooms'), AppHeaderTab(label: 'Friends'), AppHeaderTab(label: 'Unread')],
              ),
            ),
            SizedBox(height: 10.h),
            Text('other lines: status ring not seen, selected radio, progress bar and arc', style: TextStyle(fontSize: 12.sp, color: AppRole.textSecondary)),
            Row(children: [
              AppAvatarRing(state: AppRingState.unseen, child: SizedBox(width: 40.w, height: 40.w, child: ColoredBox(color: AppRole.surfaceSunken))),
              SizedBox(width: 16.w),
              const Expanded(child: AppProgress.linear(value: 0.6)),
              SizedBox(width: 16.w),
              const AppProgress.circular(value: 0.6, size: 32),
            ]),
            AppRadioRow(label: 'selected', selected: true, onTap: () {}),
          ]),
        ),
      ),
    );
  }
}

void main() {
  final out = Platform.environment['SWITCH_SHOTS_DIR'];
  final tag = Platform.environment['SWITCH_SHOTS_TAG'] ?? 'shot';
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
  });

  for (final identity in loadIdentities().entries) {
    for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
      testWidgets('shot: switch and tabs, ${identity.key}, ${look.name}', (tester) async {
        if (!enabled) return;
        addTearDown(() => AppThemeMode.setForTest(null));
        PanelColors.install({'light': identity.value['light'], 'dark': identity.value['dark']});
        AppThemeMode.setForTest(look);
        tester.view.physicalSize = const Size(375, 900) * 2;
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
        final switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
        final on = switches.first;
        final track = on.trackColor!.resolve({})!;
        final thumb = on.thumbColor!.resolve({})!;
        final page = ColorManager.scaffoldBg;
        final card = AppRole.surface;
        double c(Color a, Color b) => ColorManager.contrastRatio(a, b);
        final underline = tester.widget<TabBar>(find.byType(TabBar).first).unselectedLabelColor!;
        final indicator = tester.widget<TabBar>(find.byType(TabBar).first).indicatorColor!;
        final pill = (tester.widget<TabBar>(find.byType(TabBar).at(1)).indicator! as BoxDecoration).color!;
        final ring = AppAvatarRing.colorOf(AppRingState.unseen)!;
        final header = tester.widget<TabBar>(find.byType(TabBar).last).unselectedLabelStyle!.color!;
        final text = 'underline indicator ${_hex(indicator)} on the page = ${c(indicator, page).toStringAsFixed(2)}:1, on the card = ${c(indicator, card).toStringAsFixed(2)}:1\n'
            'pill ${_hex(pill)} on the page = ${c(pill, page).toStringAsFixed(2)}:1, on the card = ${c(pill, card).toStringAsFixed(2)}:1\n'
            'status ring ${_hex(ring)} on the page = ${c(ring, page).toStringAsFixed(2)}:1, on the card = ${c(ring, card).toStringAsFixed(2)}:1\n'
            'on track ${_hex(track)} on the page ${_hex(page)} = ${c(track, page).toStringAsFixed(2)}:1, on the card ${_hex(card)} = ${c(track, card).toStringAsFixed(2)}:1\n'
            'on thumb ${_hex(thumb)} on the track = ${c(thumb, track).toStringAsFixed(2)}:1\n'
            'underline idle tab ${_hex(underline)} on the page = ${c(Color.alphaBlend(underline, page), page).toStringAsFixed(2)}:1, on the card = ${c(Color.alphaBlend(underline, card), card).toStringAsFixed(2)}:1\n'
            'header idle tab on the page = ${c(Color.alphaBlend(header, page), page).toStringAsFixed(2)}:1, on the card = ${c(Color.alphaBlend(header, card), card).toStringAsFixed(2)}:1\n';
        await tester.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await boundary.toImage(pixelRatio: 2);
          final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
          File('$out/${tag}_${identity.key}_${look.name}.png').writeAsBytesSync(bytes.buffer.asUint8List());
          File('$out/${tag}_${identity.key}_${look.name}.txt').writeAsStringSync(text);
        });
      });
    }
  }
}
