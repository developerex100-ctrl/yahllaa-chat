import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/domain/entities/user_top_entity.dart';
import 'package:general/src/features/ranking/domain/rank_standing.dart';
import 'package:general/src/features/ranking/presentation/old_ranking/widgets/old_rank_self_row.dart';
import 'package:general/src/features/ranking/ranking_colors.dart';
import '../../support/panel_colors_fixture.dart';

/// The "You" chip on the reader's own row reads (>= 4.5) on whatever colour the board is. It is measured on what is PAINTED: the row is
/// drawn into an image, the fill of the chip is the pixel in its padding and the ink is the colour of the text on it. The chip used to be
/// a layer of the ink over the row, which pulls the fill toward the text: 3.26:1 on the red light charm board, 3.3:1 on the yellow dark one.
const _rowsPerPicture = 30;

String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

class _Picture {
  _Picture(this.width, this.data);
  final int width;
  final ByteData data;

  Color at(int x, int y) {
    final i = (y * width + x) * 4;
    return Color.fromARGB(255, data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2));
  }
}

void main() {
  const self = UserTopEntity(
    userId: 501,
    name: 'Layan',
    avatar: '',
    standing: RankStanding(rank: 5, score: 4200, scoreText: '4.2K', gapToAbove: 1200, gapToAboveText: '1.2K', isMe: true),
  );

  /// A reader who is on no board yet: their figure and the line that says so ("Not ranked yet"), no rank to print.
  const unranked = UserTopEntity(
    userId: 501,
    name: 'Layan',
    avatar: '',
    standing: RankStanding(isMe: true, score: 0, scoreText: '0'),
  );

  /// Draws one row per board colour and returns, for each, the pixel of the row's panel, the pixel of the chip's fill, the ink of the "You"
  /// and every other text of the row with its colour.
  Future<List<({Color board, Color panel, Color fill, Color ink, List<(String, Color)> texts})>> paint(
    WidgetTester tester,
    List<Color> boards, {
    UserTopEntity entity = self,
  }) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final out = <({Color board, Color panel, Color fill, Color ink, List<(String, Color)> texts})>[];
    for (var from = 0; from < boards.length; from += _rowsPerPicture) {
      final batch = boards.sublist(from, (from + _rowsPerPicture).clamp(0, boards.length));
      final key = GlobalKey();
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(400, 900),
          builder: (_, __) => MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: RepaintBoundary(
                  key: key,
                  child: Column(
                    children: [for (final b in batch) OldRankSelfRow(self: entity, index: 1, boardColor: b)],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final picture = (await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        return _Picture(image.width, bytes);
      }))!;
      final origin = tester.getTopLeft(find.byKey(key));
      for (var i = 0; i < batch.length; i++) {
        final rowFinder = find.byType(OldRankSelfRow).at(i);
        final you = find.descendant(of: rowFinder, matching: find.text('You'));
        // The chip is the nearest box around the word.
        final chip = tester.getRect(find.ancestor(of: you, matching: find.byType(Container)).first).shift(-origin);
        final row = tester.getRect(rowFinder).shift(-origin);
        final label = tester.widget<Text>(you);
        expect(chip.width, lessThan(row.width / 3), reason: 'the box around "You" is the chip, not the row');
        // A pixel of the panel (the row's padding) and one of the chip (its padding, left of the word).
        final cy = chip.center.dy.round();
        final fills = [for (final dy in [-3, 0, 3]) picture.at(chip.left.round() + 4, cy + dy)];
        expect(fills.toSet(), hasLength(1), reason: 'the chip is one flat fill where it is sampled');
        // The letter of an avatar with no picture is written on the avatar, not on the panel.
        final onAvatar = tester.widgetList<Text>(find.descendant(of: find.descendant(of: rowFinder, matching: find.byType(UserImage)), matching: find.byType(Text))).toSet();
        final texts = [
          for (final t in tester.widgetList<Text>(find.descendant(of: rowFinder, matching: find.byType(Text))))
            if ((t.data ?? '').isNotEmpty && t.data != 'You' && !onAvatar.contains(t)) (t.data!, t.style!.color!),
        ];
        out.add((board: batch[i], panel: picture.at(row.left.round() + 3, cy), fill: fills.first, ink: label.style!.color!, texts: texts));
      }
    }
    return out;
  }

  /// A spread of colours the panel could give a board: every hue in steps of 20 degrees, two saturations, six lightnesses.
  final spectrum = <Color>[
    for (var h = 0; h < 360; h += 20)
      for (final s in [0.4, 0.8])
        for (final l in [0.2, 0.3, 0.4, 0.5, 0.6, 0.7]) HSLColor.fromAHSL(1, h.toDouble(), s, l).toColor(),
  ];

  testWidgets('any board colour: the painted "You" chip reads (>= 4.5), and is a chip (differs from the row)', (tester) async {
    final rows = await paint(tester, spectrum);
    expect(rows, hasLength(spectrum.length));
    final bad = <String>[];
    var chipless = 0;
    for (final r in rows) {
      final ratio = ColorManager.contrastRatio(r.ink, r.fill);
      if (ratio < 4.5) bad.add('board ${_hex(r.board)}: ink ${_hex(r.ink)} on the painted chip ${_hex(r.fill)} = ${ratio.toStringAsFixed(2)}');
      if (r.fill == r.panel) chipless++;
    }
    expect(bad, isEmpty, reason: '${bad.length} of ${rows.length}:\n${bad.take(12).join('\n')}');
    expect(chipless, lessThan(rows.length ~/ 10), reason: 'the chip is drawn: its fill is not the row\'s own');
  });

  testWidgets('any board colour: every line of the reader\'s own row reads on its panel (>= 4.5), "Not ranked yet" too', (tester) async {
    for (final entity in [self, unranked]) {
      final rows = await paint(tester, spectrum, entity: entity);
      final bad = <String>[];
      for (final r in rows) {
        for (final t in r.texts) {
          // A text with alpha is what the eye gets: the ink blended into the panel it is on.
          final seen = Color.alphaBlend(t.$2, r.panel);
          final ratio = ColorManager.contrastRatio(seen, r.panel);
          if (ratio < 4.5) bad.add('board ${_hex(r.board)}: "${t.$1}" is ${_hex(seen)} on ${_hex(r.panel)} = ${ratio.toStringAsFixed(2)}');
        }
      }
      expect(bad, isEmpty, reason: '${entity == self ? 'ranked' : 'unranked'} reader, ${bad.length} lines of ${rows.length} rows:\n${bad.take(12).join('\n')}');
      if (entity == unranked) {
        expect(rows.first.texts.map((t) => t.$1), contains('Not ranked yet'), reason: 'the line is on the row');
      }
    }
  });

  // The boards an identity gives: all seven of the new look, the three of the previous one and its fallback, light and dark. The identity
  // files are the panel's own (the shape the server's PanelPalette computes); a checkout without them still has the bundled colours.
  final identityDir = Directory('E:/New projects/_ops/qa/panel-colors/six');
  final identities = <String>[
    'bundled',
    for (final n in ['default', 'red', 'yellow_cream']) if (File('${identityDir.path}/$n.json').existsSync()) n,
  ];
  for (final id in identities) {
    for (final dark in [false, true]) {
      testWidgets('$id ${dark ? 'dark' : 'light'}: every board of both skins carries a "You" chip that reads (>= 4.5)', (tester) async {
        final roles = jsonDecode(
          File(id == 'bundled' ? panelColorsFixturePath : '${identityDir.path}/$id.json').readAsStringSync(),
        ) as Map<String, dynamic>;
        PanelColors.install({'version': id, 'light': roles['light'], 'dark': roles['dark']});
        AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
        ConstantsManager.colorsNotifier.value++;
        addTearDown(() => AppThemeMode.setForTest(null));
        final boards = [
          ...RankingColors.boardBackgrounds,
          RankingColors.boardBackgroundDefault,
          ...RankingColors.oldBackgrounds,
          RankingColors.oldBackgroundDefault,
        ];
        final rows = await paint(tester, boards);
        for (final r in rows) {
          final ratio = ColorManager.contrastRatio(r.ink, r.fill);
          expect(ratio, greaterThanOrEqualTo(4.5), reason: 'board ${_hex(r.board)}: ink ${_hex(r.ink)} on the painted chip ${_hex(r.fill)} = ${ratio.toStringAsFixed(2)}');
        }
      });
    }
  }
}
