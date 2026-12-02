import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/ui/app_button.dart';
import 'package:general/src/core/widgets/home_actions_row.dart';

/// The home header draws whatever features registered as header actions — the
/// ranking trophy today — in the style the header gives, and nothing when no
/// feature did (a base without rankings has no trophy and no dead route).
/// A stand-in for a feature's header action: the row only needs the slot.
final HomeAction _trophy = HomeAction(
  id: 'trophy',
  order: 20,
  feature: 'trophy_feature',
  builder: (context) {
    final style = HomeActionStyle.of(context);
    return IconButton(
      onPressed: () => Navigator.pushNamed(context, '/trophy', arguments: 1),
      icon: Icon(Icons.emoji_events, color: style.color, size: style.size),
      iconSize: style.size,
    );
  },
);

void main() {
  tearDown(() {
    homeActions.clear();
    AppFeatures.reset();
  });

  Widget host({Color color = const Color(0xFF123456), double size = 31}) =>
      MaterialApp(
        home: Scaffold(body: HomeActionsRow(color: color, size: size)),
      );

  testWidgets('with nothing registered the row is empty', (tester) async {
    await tester.pumpWidget(host());
    expect(find.byType(IconButton), findsNothing);
  });

  testWidgets('the action takes the header ink and size', (tester) async {
    homeActions.register(_trophy);
    await tester.pumpWidget(host());
    final icon = tester.widget<Icon>(find.byIcon(Icons.emoji_events));
    expect(icon.color, const Color(0xFF123456));
    expect(icon.size, 31);
  });

  testWidgets('tapping it opens its route with its argument',
      (tester) async {
    homeActions.register(_trophy);
    RouteSettings? pushed;
    await tester.pumpWidget(MaterialApp(
      onGenerateRoute: (s) {
        pushed = s;
        return MaterialPageRoute(builder: (_) => const SizedBox());
      },
      home: const Scaffold(
          body: HomeActionsRow(color: Color(0xFF000000), size: 24)),
    ));
    await tester.tap(find.byIcon(Icons.emoji_events));
    await tester.pump();
    expect(pushed?.name, '/trophy');
    expect(pushed?.arguments, 1);
  });

  testWidgets('closing the feature removes the action', (tester) async {
    homeActions.register(_trophy);
    AppFeatures.applyFromJson({'trophy_feature': {'enabled': false}});
    await tester.pumpWidget(host());
    expect(find.byIcon(Icons.emoji_events), findsNothing);
  });

  testWidgets('registering the module twice (container rebuild) keeps one '
      'trophy', (tester) async {
    homeActions
      ..register(_trophy)
      ..register(_trophy);
    await tester.pumpWidget(host());
    expect(find.byIcon(Icons.emoji_events), findsOneWidget);
  });

  test('each header hands the trophy its own ink and size', () {
    String src(String p) => File(p)
        .readAsStringSync()
        .replaceAll(String.fromCharCode(13), '');
    String flat(String p) => src(p).replaceAll(RegExp(r'\s+'), '');
    expect(
        flat('lib/src/features/room/home_looks/header_tabs/widgets/bar_games_header_bar.dart')
            .contains('HomeActionsRow(color:ColorManager.iconColor,size:30.h,'),
        isTrue);
    expect(
        flat('lib/src/features/room/home_looks/chip_filters/widgets/slim_header_bar.dart')
            .contains('HomeActionsRow(color:accent,size:26.h,'),
        isTrue);
  });

  test('both themed headers draw actions through the slot, not their own '
      'trophy button', () {
    for (final f in const [
      'lib/src/features/room/home_looks/header_tabs/widgets/bar_games_header_bar.dart',
      'lib/src/features/room/home_looks/chip_filters/widgets/slim_header_bar.dart',
    ]) {
      final s = File(f).readAsStringSync();
      expect(s.contains('HomeActionsRow('), isTrue, reason: f);
      expect(s.contains('Routes.rankScreen'), isFalse, reason: f);
      expect(s.contains('Icons.emoji_events'), isFalse, reason: f);
    }
  });

  group('cell', () {
    final second = HomeAction(id: 'second', order: 30, feature: 'trophy_feature', builder: (context) => const SizedBox(key: ValueKey('second_body'), width: 10, height: 10));

    testWidgets('without a cell the row holds the builders directly', (tester) async {
      homeActions..register(_trophy)..register(second);
      await tester.pumpWidget(host());
      final row = tester.widget<Row>(find.descendant(of: find.byType(HomeActionsRow), matching: find.byType(Row)).first);
      expect(row.children, hasLength(2));
      expect(row.children.every((c) => c is Builder), isTrue);
      expect(row.children.map((c) => c.key), [const ValueKey('trophy'), const ValueKey('second')], reason: 'each builder keeps the key of its action id');
      expect(find.byKey(const ValueKey('trophy')), findsOneWidget);
    });

    testWidgets('with a cell every action is wrapped in it', (tester) async {
      homeActions..register(_trophy)..register(second);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: HomeActionsRow(cell: (a) => SizedBox(key: UniqueKey(), width: 36, height: 36, child: a))),
      ));
      final cells = find.descendant(of: find.byType(HomeActionsRow), matching: find.byWidgetPredicate((w) => w is SizedBox && w.width == 36 && w.height == 36));
      expect(cells, findsNWidgets(2));
      expect(find.descendant(of: cells.first, matching: find.byIcon(Icons.emoji_events)), findsOneWidget);
      expect(find.descendant(of: cells.last, matching: find.byKey(const ValueKey('second_body'))), findsOneWidget);
      final keyed = tester.widgetList<KeyedSubtree>(find.descendant(of: find.byType(HomeActionsRow), matching: find.byType(KeyedSubtree))).where((k) => k.key is ValueKey<String>);
      expect(keyed.map((k) => k.key), [const ValueKey('trophy'), const ValueKey('second')], reason: 'the action id key sits outside the cell, so a reorder keeps each action state');
      for (final k in keyed) {
        expect(k.child, isA<SizedBox>(), reason: 'the cell is the direct child of the keyed subtree');
      }
      expect(find.byKey(const ValueKey('trophy')), findsOneWidget);
    });

    testWidgets('a body / tabBody row is a column and wraps each action in the cell too, keys outside', (tester) async {
      for (final placement in [HomeActionPlacement.tabBody, HomeActionPlacement.body]) {
        homeActions.clear();
        for (final id in ['one', 'two']) {
          homeActions.register(HomeAction(id: id, order: id == 'one' ? 10 : 20, feature: 'trophy_feature', placement: placement, builder: (c) => Text(id)));
        }
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: HomeActionsRow(placement: placement, cell: (a) => SizedBox(key: UniqueKey(), height: 20, child: a))),
        ));
        expect(find.descendant(of: find.byType(HomeActionsRow), matching: find.byType(Column)), findsOneWidget, reason: '$placement');
        final cells = find.descendant(of: find.byType(HomeActionsRow), matching: find.byWidgetPredicate((w) => w is SizedBox && w.height == 20));
        expect(cells, findsNWidgets(2), reason: '$placement');
        expect(find.descendant(of: cells.first, matching: find.text('one')), findsOneWidget);
        expect(find.descendant(of: cells.last, matching: find.text('two')), findsOneWidget);
        final column = tester.widget<Column>(find.descendant(of: find.byType(HomeActionsRow), matching: find.byType(Column)));
        expect(column.children.map((c) => c.key), [const ValueKey('one'), const ValueKey('two')], reason: '$placement: keys on the column children');
        expect(column.children.every((c) => c is KeyedSubtree), isTrue, reason: placement.toString());
      }
    });

    testWidgets('a 48 dp AppIconButton in a 36 cell with FittedBox(scaleDown) shrinks, it is not cropped', (tester) async {
      homeActions.register(HomeAction(
        id: 'kit',
        order: 10,
        feature: 'trophy_feature',
        builder: (context) => AppIconButton(icon: Icons.star, onPressed: () {}, semanticLabel: 'kit'),
      ));
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: HomeActionsRow(cell: (a) => SizedBox(width: 36, height: 36, child: FittedBox(fit: BoxFit.scaleDown, child: a))),
        ),
      )));
      final box = tester.getRect(find.byType(AppIconButton)); // painted rect: FittedBox scales by transform, the laid-out size stays 48
      expect(box.width, closeTo(36, 0.01));
      expect(box.height, closeTo(36, 0.01));
      final cellRect = tester.getRect(find.byType(FittedBox));
      expect(cellRect.size, const Size(36, 36));
      expect(cellRect.contains(tester.getRect(find.byType(AppIconButton)).topLeft), isTrue);
      expect(tester.getRect(find.byType(AppIconButton)).bottomRight.dx, lessThanOrEqualTo(cellRect.right + 0.01));
    });
  });
}
