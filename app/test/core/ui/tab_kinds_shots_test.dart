import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';

import 'identity_roles.dart';

/// Not a regression test: a SCREENSHOT TOOL for the one tab system (underline, pill, onPicture, and the header bar, each with the second tab selected), and
/// for `KitLibraryScreen` itself (the kit's own page), for the identities of the panel in the light and the dark look. Does nothing unless TAB_SHOTS_DIR is
/// set; writes tabs_<identity>_<look>.png and kit_<identity>_<look>.png there.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

class _NoWords extends AssetLoader {
  const _NoWords();

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) async => const {};
}

class _Tabs extends StatefulWidget {
  const _Tabs();

  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> with TickerProviderStateMixin {
  late final List<TabController> c = [for (var i = 0; i < 7; i++) TabController(length: 3, vsync: this, initialIndex: 1)];

  @override
  void dispose() {
    for (final x in c) {
      x.dispose();
    }
    super.dispose();
  }

  Widget _label(String t) => Padding(
        padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 4.h),
        child: Text(t, style: TextStyle(fontSize: 12.sp, color: AppRole.textSecondary)),
      );

  @override
  Widget build(BuildContext context) {
    const labels = ['Rooms', 'Friends', 'Unread'];
    return Scaffold(
      backgroundColor: ColorManager.scaffoldBg,
      body: SafeArea(
        child: ListView(children: [
          _label('underline (pages)'),
          AppTabBar(controller: c[0], labels: labels),
          _label('underline on a card'),
          AppCard(child: AppTabBar(controller: c[1], labels: labels)),
          _label('pill'),
          Padding(padding: EdgeInsets.symmetric(horizontal: 16.w), child: AppTabBar(controller: c[2], kind: AppTabKind.pill, labels: labels)),
          _label('onPicture (the dark photo is the dark look page)'),
          Container(color: AppRole.fixedDarkBg, child: AppTabBar(controller: c[3], kind: AppTabKind.onPicture, labels: labels)),
          _label('onPicture over a light picture'),
          Container(color: AppRole.fixedDarkText, child: AppTabBar(controller: c[5], kind: AppTabKind.onPicture, labels: labels)),
          _label('pill, four tabs'),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 20.w),
            child: DefaultTabController(length: 4, child: AppTabBar(kind: AppTabKind.pill, labels: const ['Hourly', 'Daily', 'Weekly', 'Monthly'])),
          ),
          _label('header (page title scale), with a tag'),
          AppHeaderTabBar(controller: c[4], tabs: const [AppHeaderTab(label: 'Rooms'), AppHeaderTab(label: 'Friends', tag: 'New'), AppHeaderTab(label: 'Unread')]),
          _label('header onPicture'),
          Container(
            color: AppRole.fixedDarkBg,
            child: DefaultTabController(
              length: 3,
              child: AppHeaderTabBar(kind: AppTabKind.onPicture, tabs: const [AppHeaderTab(label: 'Rooms'), AppHeaderTab(label: 'Friends'), AppHeaderTab(label: 'Unread')]),
            ),
          ),
        ]),
      ),
    );
  }
}

void main() {
  final out = Platform.environment['TAB_SHOTS_DIR'];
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
      for (final (name, home, height) in [('tabs', const _Tabs(), 800.0), ('kit', const KitLibraryScreen(), 812.0)]) {
        testWidgets('shot: $name, ${identity.key}, ${look.name}', (tester) async {
          if (!enabled) return;
          if (name == 'kit' && !{'default', 'purple', 'yellow'}.contains(identity.key)) return;
          addTearDown(() => AppThemeMode.setForTest(null));
          PanelColors.install({'light': identity.value['light'], 'dark': identity.value['dark']});
          AppThemeMode.setForTest(look);
          tester.view.physicalSize = Size(375, height) * 2;
          tester.view.devicePixelRatio = 2;
          addTearDown(tester.view.reset);
          final key = GlobalKey();
          const locale = Locale('en');
          await tester.pumpWidget(RepaintBoundary(
            key: key,
            child: EasyLocalization(
              supportedLocales: const [locale],
              path: 'unused',
              fallbackLocale: locale,
              saveLocale: false,
              assetLoader: const _NoWords(),
              startLocale: locale,
              child: Builder(
                builder: (context) => ScreenUtilInit(
                  designSize: const Size(375, 812),
                  builder: (_, __) => MaterialApp(
                    debugShowCheckedModeBanner: false,
                    theme: LightTheme.theme,
                    localizationsDelegates: context.localizationDelegates,
                    supportedLocales: context.supportedLocales,
                    locale: context.locale,
                    home: home,
                  ),
                ),
              ),
            ),
          ));
          for (var i = 0; i < 3; i++) {
            await tester.pump(const Duration(milliseconds: 300));
          }
          if (name == 'kit') {
            await tester.scrollUntilVisible(find.byType(TabBar), 300, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical).first);
            await tester.drag(find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical).first, const Offset(0, 330));
            await tester.pump(const Duration(milliseconds: 300));
          }
          await tester.runAsync(() async {
            final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final img = await boundary.toImage(pixelRatio: 2);
            final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
            File('$out/${name}_${identity.key}_${look.name}.png').writeAsBytesSync(bytes.buffer.asUint8List());
          });
        });
      }
    }
  }
}
