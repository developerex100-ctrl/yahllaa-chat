import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/levels/view/level_page.dart';

/// The card of a level page is the accent a buyer picks, and its ink and the panel under the two figures must read on ANY accent, not on the
/// three identities the shots were taken for. These tests sweep the colour space with the contrast the card is judged by (WCAG, 4.5:1 for small
/// text) and hold the card to it: the ink reads on the card, and the panel (the card moved away from the ink) reads at least as well.
void main() {
  /// Every accent the grid of hue (every 4 degrees), saturation and lightness reaches, greys included.
  final accents = <Color>[
    for (var h = 0; h < 360; h += 4)
      for (final s in [0.0, 0.25, 0.5, 0.75, 1.0])
        for (var l = 0.05; l <= 0.951; l += 0.05) HSLColor.fromAHSL(1, h.toDouble(), s, l).toColor(),
  ];

  /// The inks the panel can hand the card as `on_primary`: white, the dark the panel computes for the light and the dark look, black, a grey
  /// that reads on nothing, and the accent itself (an ink nobody can see).
  Color grey() => const Color(0xFF808080);
  final onAccents = <Color Function(Color accent)>[
    (_) => const Color(0xFFFFFFFF),
    (_) => const Color(0xFF0B1020),
    (_) => const Color(0xFF0B1221),
    (_) => const Color(0xFF000000),
    (_) => grey(),
    (accent) => accent,
  ];

  double contrast(Color a, Color b) => ColorManager.contrastRatio(a, b);

  test('the sweep covers thousands of accents', () {
    expect(accents.length, greaterThan(8000));
  });

  test('the ink reads on every card, whatever on_primary the panel hands over (4.5:1)', () {
    final worst = <String>[];
    for (final accent in accents) {
      for (final make in onAccents) {
        final ink = LevelCard.inkFor(accent, make(accent));
        if (contrast(ink, accent) < 4.5) worst.add('${accent.toARGB32().toRadixString(16)} ink ${ink.toARGB32().toRadixString(16)} ${contrast(ink, accent)}');
      }
    }
    expect(worst, isEmpty, reason: worst.take(5).join('\n'));
  });

  test('the panel under the figures reads at least as well as the card, so the ink on it is 4.5:1 or more on every accent', () {
    final worst = <String>[];
    for (final accent in accents) {
      for (final make in onAccents) {
        final ink = LevelCard.inkFor(accent, make(accent));
        final panel = LevelCard.panelFor(accent, ink);
        final onPanel = contrast(ink, panel);
        if (onPanel < 4.5 || onPanel < contrast(ink, accent) - 1e-9) {
          worst.add('${accent.toARGB32().toRadixString(16)} ink ${ink.toARGB32().toRadixString(16)} card ${contrast(ink, accent)} panel $onPanel');
        }
      }
    }
    expect(worst, isEmpty, reason: worst.take(5).join('\n'));
  });

  test('the panel is the card moved away from the ink: darker under a light ink, lighter under a dark one', () {
    for (final accent in accents) {
      final ink = LevelCard.inkFor(accent, const Color(0xFFFFFFFF));
      final panel = LevelCard.panelFor(accent, ink);
      if (ink.computeLuminance() > accent.computeLuminance()) {
        expect(panel.computeLuminance(), lessThanOrEqualTo(accent.computeLuminance()), reason: '${accent.toARGB32().toRadixString(16)}: a light ink gets a darker panel');
      } else {
        expect(panel.computeLuminance(), greaterThanOrEqualTo(accent.computeLuminance()), reason: '${accent.toARGB32().toRadixString(16)}: a dark ink gets a lighter panel');
      }
    }
  });

  test('the panel is seen: on a card that is neither black nor white it is not the card colour', () {
    for (final accent in accents.where((a) => a.computeLuminance() > 0.01 && a.computeLuminance() < 0.9)) {
      final ink = LevelCard.inkFor(accent, const Color(0xFFFFFFFF));
      expect(LevelCard.panelFor(accent, ink), isNot(equals(accent)), reason: accent.toARGB32().toRadixString(16));
    }
  });

  test('the ink is the one the buttons wear (on_primary) whenever that reads on the card', () {
    for (final accent in accents) {
      for (final make in onAccents) {
        final onAccent = make(accent);
        if (contrast(onAccent, accent) >= 4.5) {
          expect(LevelCard.inkFor(accent, onAccent), onAccent, reason: '${accent.toARGB32().toRadixString(16)}: the card keeps the ink of the buttons');
        }
      }
    }
  });

  test('an ink that does not read is replaced by the black or white that does, the better of the two', () {
    for (final accent in accents) {
      final ink = LevelCard.inkFor(accent, accent);
      expect([const Color(0xFF000000), const Color(0xFFFFFFFF)], contains(ink), reason: 'an ink the colour of the card is replaced');
      expect(ink, ColorManager.inkOn(accent));
    }
  });

  // The identities the panel's six colours turned out for, in both looks: the accent and the on_primary the panel computed for it
  // (`E:/New projects/_ops/qa/panel-colors/six/`). The red one in the light look is the case that failed: a panel of the ink laid over the card
  // pulled it toward the ink and the figures read 4.3:1 there.
  const identities = <(String, String, String)>[
    ('default light', '#047857', '#FFFFFF'),
    ('default dark', '#06A779', '#0B1221'),
    ('red light', '#DC2626', '#FFFFFF'),
    ('red dark', '#E76C6C', '#0B1221'),
    ('yellow light', '#FFD400', '#0B1020'),
    ('yellow dark', '#FFD400', '#1A1811'),
  ];
  Color hex(String h) => Color(0xFF000000 | int.parse(h.substring(1), radix: 16));

  for (final (name, accentHex, onHex) in identities) {
    test('$name: the ink is the panel\'s on_primary and both the card and the panel read 4.5:1 or more', () {
      final accent = hex(accentHex);
      final ink = LevelCard.inkFor(accent, hex(onHex));
      expect(ink, hex(onHex));
      expect(contrast(ink, accent), greaterThanOrEqualTo(4.5));
      expect(contrast(ink, LevelCard.panelFor(accent, ink)), greaterThanOrEqualTo(4.5));
    });
  }

  test('the old panel (the ink laid over the card, see-through) is what the sweep is there to catch: it fails on real accents', () {
    // the same pairs, the panel the way it was drawn: Color.alphaBlend(ink at 10%, card)
    var failures = 0;
    for (final accent in accents) {
      final ink = LevelCard.inkFor(accent, const Color(0xFFFFFFFF));
      final old = Color.alphaBlend(ink.withValues(alpha: 0.1), accent);
      if (contrast(ink, old) < 4.5) failures++;
    }
    expect(failures, greaterThan(50), reason: 'the sweep must see the failure it guards against, or it proves nothing');
    // and the one real identity that failed
    final red = hex('#DC2626');
    expect(contrast(const Color(0xFFFFFFFF), Color.alphaBlend(const Color(0xFFFFFFFF).withValues(alpha: 0.1), red)), lessThan(4.5));
  });
}
