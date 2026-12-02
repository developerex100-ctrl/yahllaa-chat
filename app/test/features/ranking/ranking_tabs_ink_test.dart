import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/old_ranking/old_rank_screen.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_tab_bar.dart';
import 'package:general/src/features/ranking/ranking_colors.dart';

/// The kinds of the ranking tabs: the period row and the top row are over the picture, so both are `onMedia`, and none passes a colour or a shape.
class _Host extends StatefulWidget {
  const _Host({required this.build});
  final Widget Function(TabController) build;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with SingleTickerProviderStateMixin {
  late final TabController c = TabController(length: 4, vsync: this);
  @override
  Widget build(BuildContext context) => widget.build(c);
}

void main() {
  Future<void> pump(WidgetTester tester, Widget Function(TabController) build, {bool dark = false}) async {
    AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
    ConstantsManager.colorsNotifier.value++;
    addTearDown(() => AppThemeMode.setForTest(null));
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(home: Scaffold(body: _Host(build: build))),
    ));
    await tester.pump();
  }

  for (final dark in [false, true]) {
    testWidgets('old period pills, ${dark ? 'dark' : 'light'}: onMedia kind, no paint of its own', (tester) async {
      await pump(tester, (c) => OldInnerTabBar(tabController: c, color: RankingColors.oldBackgrounds[0], index: 0), dark: dark);
      final bar = tester.widget<AppTabBar>(find.byType(AppTabBar));
      expect(bar.kind, AppTabKind.onMedia);
      expect(bar.indicator, isNull);
      expect(bar.indicatorColor, isNull);
      expect(bar.trackColor, isNull);
    });

    testWidgets('top row, ${dark ? 'dark' : 'light'}: onMedia kind, solid ink', (tester) async {
      await pump(tester, (c) => TopTabBar(controller: c, titleKeys: const ['a', 'b', 'c', 'd']), dark: dark);
      final bar = tester.widget<AppTabBar>(find.byType(AppTabBar));
      expect(bar.kind, AppTabKind.onMedia);
      expect(bar.activeColor, isNull);
      expect(bar.inactiveColor, isNull);
      final tabs = tester.widget<TabBar>(find.byType(TabBar));
      expect(tabs.labelColor, AppRole.fixedDarkText);
      expect(tabs.labelColor!.a, 1.0);
    });
  }
}
