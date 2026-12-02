import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/domain/entities/user_top_entity.dart';
import 'package:general/src/features/ranking/domain/rank_standing.dart';
import 'package:general/src/features/ranking/presentation/old_ranking/old_rank_screen.dart';
import 'package:general/src/features/ranking/ranking_colors.dart';
import '../../support/panel_colors_fixture.dart';

/// The previous skin writes the names of its podium on a plate of the board's own colour, and the ink on it is computed from that colour.
/// It used to be white on a glow that did not even cover the text: 1.43:1 on the yellow identity, 3.2:1 on the red dark one. Measured on
/// what is PAINTED: every name is drawn into an image over a white page and over a black one (the picture behind a podium is anything
/// between), the plate is the pixel in its padding and the ink is the colour of each text written on it.
const _namesPerPicture = 12;
const _white = Color(0xFFFFFFFF);
const _black = Color(0xFF000000);

String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

class _Picture {
  _Picture(this.origin, this.width, this.data);
  final Offset origin;
  final int width;
  final ByteData data;

  /// The pixel at a point of the screen.
  Color at(Offset p) {
    final x = (p.dx - origin.dx).round(), y = (p.dy - origin.dy).round();
    final i = (y * width + x) * 4;
    return Color.fromARGB(255, data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2));
  }
}

typedef _Written = ({String text, Color ink, bool onPlate});
typedef _Drawn = ({Color board, Color plate, Color plateOnBlack, List<_Written> texts});

void main() {
  const leader = UserTopEntity(userId: 11, name: 'Layan', avatar: '', standing: RankStanding(rank: 1));
  const second = UserTopEntity(
    userId: 12,
    name: 'Dana',
    avatar: '',
    standing: RankStanding(rank: 2, gapToAbove: 1200, gapToAboveText: '1.2K'),
  );
  const empty = UserTopEntity(userId: 0, name: '', avatar: '');

  setUp(Places.clear);

  Future<_Picture> picture(WidgetTester tester, Color page, List<Widget> names) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(400, 900),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RepaintBoundary(
                key: key,
                child: ColoredBox(
                  color: page,
                  child: Column(
                    children: [
                      for (final n in names) SizedBox(width: 400, height: 120, child: Center(child: SizedBox(width: 144, child: n))),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final origin = tester.getTopLeft(find.byKey(key));
    return (await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      return _Picture(origin, image.width, (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!);
    }))!;
  }

  /// Draws one podium name per board colour, over a white page and over a black one.
  Future<List<_Drawn>> draw(
    WidgetTester tester,
    List<Color> boards, {
    UserTopEntity user = second,
    bool wealth = true,
  }) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final out = <_Drawn>[];
    for (var from = 0; from < boards.length; from += _namesPerPicture) {
      final batch = boards.sublist(from, (from + _namesPerPicture).clamp(0, boards.length));
      List<Widget> names() => [
            for (final b in batch) OldPodiumName(userTopEntity: user, plate: b, isWealth: wealth),
          ];
      final onBlack = await picture(tester, _black, names());
      final onWhite = await picture(tester, _white, names());
      for (var i = 0; i < batch.length; i++) {
        final plate = find.byKey(const ValueKey('old_podium_plate')).at(i);
        final rect = tester.getRect(plate);
        final spot = Offset(rect.left + 4, rect.center.dy);
        final written = <_Written>[];
        for (final t in tester.widgetList<Text>(find.descendant(of: plate, matching: find.byType(Text)))) {
          if ((t.data ?? '').isEmpty) continue;
          final box = tester.getRect(find.descendant(of: plate, matching: find.text(t.data!)).first);
          written.add((text: t.data!, ink: t.style!.color!, onPlate: rect.inflate(1).contains(box.topLeft) && rect.inflate(1).contains(box.bottomRight)));
        }
        out.add((board: batch[i], plate: onWhite.at(spot), plateOnBlack: onBlack.at(spot), texts: written));
      }
    }
    return out;
  }

  void expectReads(List<_Drawn> drawn, {int texts = 3}) {
    final bad = <String>[];
    for (final d in drawn) {
      // The board colour, opaque: painted into 8 bits, so a channel may differ from the float one by a step.
      for (final shift in [16, 8, 0]) {
        expect(((d.plate.toARGB32() >> shift) & 0xFF) - ((d.board.toARGB32() >> shift) & 0xFF), inInclusiveRange(-1, 1), reason: 'the plate of ${_hex(d.board)} is painted as ${_hex(d.plate)}');
      }
      expect(d.plateOnBlack.toARGB32(), d.plate.toARGB32(), reason: 'what is behind the plate does not show through it');
      expect(d.texts.length, greaterThanOrEqualTo(texts), reason: 'the name, the label and the figure are written on the plate');
      for (final t in d.texts) {
        final ratio = ColorManager.contrastRatio(t.ink, d.plate);
        if (ratio < 4.5) bad.add('plate ${_hex(d.board)}: "${t.text}" in ${_hex(t.ink)} = ${ratio.toStringAsFixed(2)}');
        if (!t.onPlate) bad.add('plate ${_hex(d.board)}: "${t.text}" is not on the plate');
      }
    }
    expect(bad, isEmpty, reason: '${bad.length}:\n${bad.take(12).join('\n')}');
  }

  /// Every hue in steps of 60 degrees, seven lightnesses.
  final spectrum = <Color>[
    for (var h = 0; h < 360; h += 60)
      for (final l in [0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8]) HSLColor.fromAHSL(1, h.toDouble(), 0.8, l).toColor(),
  ];

  testWidgets('any board colour: every text of a podium name reads on its plate (>= 4.5), whatever is behind', (tester) async {
    expectReads(await draw(tester, spectrum));
  });

  testWidgets('a board that is not the wealth one still writes on the plate; the leader says "Top 1" on it', (tester) async {
    expectReads(await draw(tester, spectrum.take(_namesPerPicture).toList(), wealth: false));
    final top = await draw(tester, spectrum.take(_namesPerPicture).toList(), user: leader);
    expectReads(top, texts: 2);
    expect(top.first.texts.map((t) => t.text), contains('Top 1'));
  });

  testWidgets('a long name and a long figure stay on the plate, inside the slot: nothing overflows', (tester) async {
    const long = UserTopEntity(
      userId: 14,
      name: 'Abdelrahman Al-Mutawakkil Bin Hisham',
      avatar: '',
      standing: RankStanding(rank: 3, gapToAbove: 123456789, gapToAboveText: '123.5M'),
    );
    final drawn = await draw(tester, [const Color(0xFFFFD400), const Color(0xFF1D2B64)], user: long);
    expect(tester.takeException(), isNull, reason: 'the name is up to 130 wide and the slot 144: the plate leaves it room');
    expectReads(drawn);
    expect(tester.getRect(find.byKey(const ValueKey('old_podium_plate')).first).width, lessThanOrEqualTo(144));
    // The name scrolls when it does not fit: let the tree go so the scrolling loop ends before the test does.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a place nobody holds has no plate', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await picture(tester, _white, [const OldPodiumName(userTopEntity: empty, plate: Color(0xFFFFD400))]);
    expect(find.byKey(const ValueKey('old_podium_plate')), findsNothing);
    await picture(tester, _white, [const OldPodiumName(userTopEntity: null, plate: Color(0xFFFFD400))]);
    expect(find.byKey(const ValueKey('old_podium_plate')), findsNothing);
  });

  testWidgets('a VIP name colour stays while it reads on the plate and gives way when it would hide the name', (tester) async {
    const gold = UserTopEntity(userId: 13, name: 'Vip', avatar: '', colorName: '#FFD400', standing: RankStanding(rank: 3));
    final onYellow = await draw(tester, [const Color(0xFFFFD400)], user: gold);
    final name = onYellow.single.texts.firstWhere((t) => t.text == 'Vip');
    expect(ColorManager.contrastRatio(name.ink, onYellow.single.plate), greaterThanOrEqualTo(4.5), reason: 'a yellow name on a yellow plate would vanish');
    final onBlue = await draw(tester, [const Color(0xFF1D2B64)], user: gold);
    expect(onBlue.single.texts.firstWhere((t) => t.text == 'Vip').ink.toARGB32(), 0xFFFFD400, reason: 'the VIP colour is kept where it reads');
  });

  // The boards an identity gives the previous skin: its three board colours and the fallback, in both looks.
  final identityDir = Directory('E:/New projects/_ops/qa/panel-colors/six');
  final identities = <String>[
    'bundled',
    for (final n in ['default', 'red', 'yellow_cream']) if (File('${identityDir.path}/$n.json').existsSync()) n,
  ];
  for (final id in identities) {
    for (final dark in [false, true]) {
      testWidgets('$id ${dark ? 'dark' : 'light'}: the podium names of every board read on their plate (>= 4.5)', (tester) async {
        final roles = jsonDecode(
          File(id == 'bundled' ? panelColorsFixturePath : '${identityDir.path}/$id.json').readAsStringSync(),
        ) as Map<String, dynamic>;
        PanelColors.install({'version': id, 'light': roles['light'], 'dark': roles['dark']});
        AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
        ConstantsManager.colorsNotifier.value++;
        addTearDown(() => AppThemeMode.setForTest(null));
        expectReads(await draw(tester, [...RankingColors.oldBackgrounds, RankingColors.oldBackgroundDefault]));
      });
    }
  }
}
