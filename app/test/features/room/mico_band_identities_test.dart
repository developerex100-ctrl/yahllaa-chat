import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:general/src/features/room/home_looks/mico/mico_band.dart';
import 'package:general/src/features/room/home_looks/mico/mico_palette.dart';
import 'package:general/src/features/room/home_looks/mico/mico_room_row.dart';
import 'package:general/src/features/room/home_looks/mico/mico_room_card.dart';

import '../../core/ui/identity_roles.dart';

// The mico band and its ink: the theme's FIXED palette (owner decision 2026-11-23, mico_palette.dart), the same on all eight identities in both looks, with the REAL
// MICO colours (spec 2.1: seven points, 1.85 to 2.93:1 for white). White does not hold 3:1 on them, and the real MICO draws it CLEAN: no halo, no darkened colour (owner
// decision 2026-11-24: "the words on the header are like MICO exactly", measured on its screenshots: no shadow around the glyphs, the idle word is white at about 72%).
// So this is a DELIBERATE exception to the 4.5:1 rule, pinned here: the contrast stays inside the real range, the ink carries no shadow, and the size rules of MicoBand
// hold (a word is 18 sp bold or more, an icon 22 or more). It stays this theme's exception (it is not a rule for the others).
void main() {
  forEveryIdentity('the band is the seven real points whatever the identity and the look; white on it is the real 1.85 to 2.93:1, with no shadow', (tester, identity, look) async {
    addTearDown(Look.reset);
    registerThemePalettes();
    Look.apply({themesPalettePoint: 'mico'});
    expect(MicoPalette.band.length, 7);
    expect(MicoBand.ink, MicoPalette.onBand, reason: 'the named mico theme keeps its white (owner 2026-11-24)');
    expect(MicoBand.shadows, isEmpty, reason: 'the real one draws the white clean');
    final contrasts = [for (final c in MicoPalette.band) ColorManager.contrastRatio(MicoBand.ink, c)];
    final worst = contrasts.reduce((a, b) => a < b ? a : b);
    final best = contrasts.reduce((a, b) => a > b ? a : b);
    expect(worst, inInclusiveRange(1.8, 1.9), reason: 'apricot, $identity ${look.name}');
    expect(best, inInclusiveRange(2.9, 3.0), reason: 'magenta, $identity ${look.name}');
    expect(MicoBand.fadedInk, MicoPalette.onBand.withValues(alpha: 0.72));
  });

  test('the palette is the real MICO one: sky, violet, magenta, pink, rose, coral, apricot (not darkened), and no halo', () {
    expect(MicoPalette.band, const [Color(0xFF7FA7FF), Color(0xFFB97BFC), Color(0xFFDC67E9), Color(0xFFF872B4), Color(0xFFFF6E96), Color(0xFFFF867A), Color(0xFFFFAC6C)]);
    expect(MicoBand.shadows, isEmpty, reason: 'no halo: the real MICO has none');
    expect(MicoBand.minTextSize, 18);
    expect(MicoBand.minIconSize, 22);
  });

  forEveryIdentity('the voice row reads: its dark inks hold 4.5:1 on both ends of its wash, in both looks', (tester, identity, look) async {
    for (final end in MicoRoomRow.fills) {
      expect(ColorManager.contrastRatio(MicoPalette.rowTitle, end), greaterThanOrEqualTo(4.5), reason: 'title on $end, $identity ${look.name}');
      expect(ColorManager.contrastRatio(MicoPalette.rowSubtitle, end), greaterThanOrEqualTo(4.5), reason: 'subtitle on $end, $identity ${look.name}');
    }
  });

  forEveryIdentity('the "Party" pill ink is the panel ink over the accent, held readable on the pill (the plain accent, or its two ends when they are alike)', (tester, identity, look) async {
    final ink = ColorManager.readableInk(AppRole.onAccent, MicoRoomCard.pillFills);
    double floor(Color c) => MicoRoomCard.pillFills.map((s) => ColorManager.contrastRatio(c, s)).reduce((a, b) => a < b ? a : b);
    expect(floor(ink), greaterThanOrEqualTo(floor(Colors.white)), reason: 'never worse than the fixed white it replaces ($identity ${look.name})');
    expect(MicoRoomCard.statusInk, ink);
    expect(MicoRoomCard.pillFills.length, ColorManager.colorDistance(AppRole.accent, AppRole.primaryEdge) < 12 ? 2 : 1, reason: 'a gradient only where the two ends are alike');
  });
}
