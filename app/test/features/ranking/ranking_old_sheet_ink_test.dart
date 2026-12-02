import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/board_standing/app_standing_label.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/domain/entities/ranking_entity.dart';
import 'package:general/src/features/ranking/domain/entities/user_top_entity.dart';
import 'package:general/src/features/ranking/domain/rank_standing.dart';
import 'package:general/src/features/ranking/presentation/old_ranking/old_rank_screen.dart';

/// The previous skin lists the rows on a sheet that is white in both looks (`onDark`). What is written on it (the figure of
/// the row, the step under it and the row number) is chosen against white, so it reads in every look and identity: the figure
/// was an amber no identity could change, the step was white on white, and the number was the dark look's light grey (2.1 to 2.3).
void main() {
  // What an identity changes: the app colour (and the ink on it), light and dark.
  const identities = <String, Map<String, Map<String, String>>>{
    'red': {
      'light': {'primary': '#DC2626', 'glow_1': '#DC2626', 'tertiary': '#EF1313', 'glow_3': '#EF1313'},
      'dark': {'primary': '#E76C6C', 'tertiary': '#F45F5F', 'glow_1': '#DC2626', 'glow_3': '#EF1313'},
    },
    'yellow': {
      'light': {'primary': '#FFD400', 'glow_1': '#FFD400', 'tertiary': '#FFD400', 'glow_3': '#FFD400', 'on_primary': '#0B1020'},
      'dark': {'primary': '#FFD400', 'tertiary': '#FFD400', 'glow_1': '#FFD400', 'glow_3': '#FFD400', 'on_primary': '#1A1811'},
    },
  };

  const row = UserTopEntity(
    userId: 4,
    name: 'Sami',
    standing: RankStanding(rank: 4, score: 3000, scoreText: '3K', gapToAbove: 1200, gapToAboveText: '1.2K'),
  );

  setUp(Places.clear);

  Future<void> pumpRow(WidgetTester tester, {required bool dark, required bool wealth}) async {
    AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
    ConstantsManager.colorsNotifier.value++;
    addTearDown(() => AppThemeMode.setForTest(null));
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: ColoredBox(
            color: AppRole.onDark,
            child: OldUserInfoRankWidget(userTopEntity: row, index: 4, isWealth: wealth),
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  for (final id in ['bundled', ...identities.keys]) {
    for (final dark in [false, true]) {
      for (final board in ['wealth', 'charm']) {
        testWidgets('$id ${dark ? 'dark' : 'light'}, $board row: the figure and the step read on the white sheet (>= 4.5)', (tester) async {
          if (id != 'bundled') PanelColors.install({'version': id, ...identities[id]!});
          await pumpRow(tester, dark: dark, wealth: board == 'wealth');

          final texts = tester
              .widgetList<Text>(find.descendant(of: find.byType(AppStandingLabel), matching: find.byType(Text)))
              .where((t) => (t.data ?? '').isNotEmpty)
              .toList();
          expect(texts.length, greaterThanOrEqualTo(2), reason: 'the figure line and the step line are both drawn');
          for (final t in texts) {
            final ink = t.style!.color!;
            expect(
              ColorManager.contrastRatio(ink, AppRole.onDark),
              greaterThanOrEqualTo(4.5),
              reason: '"${t.data}" is $ink on the white sheet',
            );
          }
        });

        testWidgets('$id ${dark ? 'dark' : 'light'}, $board row: the row number reads on the white sheet (>= 4.5)', (tester) async {
          if (id != 'bundled') PanelColors.install({'version': id, ...identities[id]!});
          await pumpRow(tester, dark: dark, wealth: board == 'wealth');

          // The number is the first text of the row. In the dark look the muted ink is a light grey: 2.1 to 2.3 on white.
          final number = tester.widget<Text>(find.text('4').first);
          expect(
            ColorManager.contrastRatio(number.style!.color!, AppRole.onDark),
            greaterThanOrEqualTo(4.5),
            reason: 'the row number is ${number.style!.color} on the white sheet',
          );
        });
      }
    }
  }

  // A board with nobody under the podium: the sheet says so, in inks that read on white. The kit's empty panel used the look's text
  // colours, light greys in the dark look: 1.1:1 on the white sheet.
  for (final id in ['bundled', ...identities.keys]) {
    for (final dark in [false, true]) {
      testWidgets('$id ${dark ? 'dark' : 'light'}: the icon and the message of the empty sheet read on white (>= 4.5)', (tester) async {
        if (id != 'bundled') PanelColors.install({'version': id, ...identities[id]!});
        AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
        ConstantsManager.colorsNotifier.value++;
        addTearDown(() => AppThemeMode.setForTest(null));
        await tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: OldRankContainerWidget(
                  usersRank: RankingEntity(userEntity: UserTopEntity(), usersEntity: [], otherUsersEntity: []),
                ),
              ),
            ),
          ),
        ));
        await tester.pump();

        final icon = tester.widget<Icon>(find.byIcon(Icons.inbox_outlined));
        final message = tester.widget<Text>(find.text('NO Data'));
        for (final ink in [icon.color!, message.style!.color!]) {
          expect(ColorManager.contrastRatio(ink, AppRole.onDark), greaterThanOrEqualTo(4.5), reason: 'the empty sheet is written in $ink on white');
        }
      });
    }
  }
}
