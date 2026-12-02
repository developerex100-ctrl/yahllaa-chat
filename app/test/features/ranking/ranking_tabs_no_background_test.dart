import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/presentation/old_ranking/old_rank_screen.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_tab_bar.dart';

import '../../core/ui/conversation_kit_helpers.dart';

/// The tabs of the ranking pages (the boards on top, the periods under them, in both skins) are the kit's AppTabBar with no box behind
/// them: the kit's `onPicture` kind paints a 72% dark band under the bar, which the owner saw as a background under the tabs.
void main() {
  late TabController controller;

  setUp(() => controller = TabController(length: 4, vsync: const TestVSync()));
  tearDown(() => controller.dispose());

  final bars = <String, Widget Function(TabController)>{
    'top boards': (c) => TopTabBar(controller: c, titleKeys: const ['a', 'b', 'c', 'd']),
    'periods (old)': (c) => OldInnerTabBar(tabController: c, index: 1, color: const Color(0xFF000000)),
  };

  for (final e in bars.entries) {
    testWidgets('${e.key}: the kit tab bar, with no band or box behind it', (tester) async {
      await tester.pumpWidget(kitHost(e.value(controller)));
      final kit = tester.widget<AppTabBar>(find.byType(AppTabBar));
      expect(kit.kind, AppTabKind.onMedia);
      expect(find.byKey(appTabScrimKey), findsNothing);
      final painted = find.descendant(of: find.byType(AppTabBar), matching: find.byType(DecoratedBox)).evaluate().where((el) {
        final d = (el.widget as DecoratedBox).decoration;
        return d is BoxDecoration && (d.color != null && d.color!.a > 0 || d.gradient != null || d.image != null);
      });
      expect(painted, isEmpty);
      expect(find.ancestor(of: find.byType(AppTabBar), matching: find.byType(ColoredBox)).evaluate().where((el) => (el.widget as ColoredBox).color.a > 0), isEmpty);
    });
  }

  test('the classic ranking screen builds no tab bar of their own and ask the kit for no band', () {
    final files = Directory('lib/src/features/ranking/presentation/old_ranking').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
    for (final f in files) {
      final src = f.readAsStringSync();
      expect(src.contains('AppTabKind.onPicture'), isFalse, reason: '${f.path} asks the kit for the dark band');
      expect(RegExp(r'(?<![A-Za-z])TabBar\(').hasMatch(src), isFalse, reason: '${f.path} builds a raw TabBar');
    }
  });
}
