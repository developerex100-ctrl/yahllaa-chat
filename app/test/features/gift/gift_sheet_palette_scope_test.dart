import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/features/gift/gift_look.dart';
import 'package:general/src/features/gift/gift_sheet_colors.dart';
import 'package:general/src/features/themes/palettes/snapy_palette.dart';
import 'package:general/src/features/themes/themes_palettes.dart';

/// The colours a gift sheet paints with come from [GiftSheetPaletteScope]: a sheet that is OPEN when the palette changes (the theme or the mode changed under it) is redrawn with the new colours, and one whose palette
/// did not change is not rebuilt for nothing.
void main() {
  const one = GiftSheetColors.mico;
  final other = GiftSheetColors(surface: const Color(0xFF123456), ink: one.ink, pink: one.pink, capsule: one.capsule, tabInactive: one.tabInactive, presetInk: one.presetInk, send: one.send, sendInk: one.sendInk);

  testWidgets('an open sheet takes the new colours when the scope gets another palette, and is left alone when it gets the same one', (tester) async {
    var builds = 0;
    Color? seen;
    final sheet = Builder(builder: (context) {
      builds++;
      seen = GiftSheetPaletteScope.of(context).surface;
      return const SizedBox();
    });
    Widget host(GiftSheetColors colors) => Directionality(textDirection: TextDirection.ltr, child: GiftSheetPaletteScope(colors: colors, child: sheet));

    await tester.pumpWidget(host(one));
    expect(seen, one.surface);
    expect(builds, 1);

    await tester.pumpWidget(host(one));
    expect(builds, 1, reason: 'the same palette: the open sheet is not rebuilt');

    await tester.pumpWidget(host(other));
    expect(seen, const Color(0xFF123456), reason: 'another palette: the open sheet is redrawn with it');
    expect(builds, 2);
  });

  testWidgets('without a scope above, the sheet reads the mico colours', (tester) async {
    Color? seen;
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: Builder(builder: (context) {
      seen = GiftSheetPaletteScope.of(context).surface;
      return const SizedBox();
    })));
    expect(seen, GiftSheetColors.mico.surface);
  });

  testWidgets('the snapy sheet is a look of the gift sheet point and its colours are the dark look of the snapy palette', (tester) async {
    lookRegistry.clear();
    registerThemePalettes();
    for (final r in giftLooks) {
      lookRegistry.register(r);
    }
    Look.apply({'themes.palette': 'snapy', GiftSheetLook.point: 'snapy'});
    expect(Look.idOf(GiftSheetLook.point), 'snapy');
    expect(identical(GiftSheetLook.of(), GiftSheetLook.snapy), isTrue, reason: 'the registry gives the snapy sheet for the id');
    final c = GiftSheetColors.snapy();
    expect(c.surface, snapyPalette.dark.page);
    expect(c.pink, snapyPalette.dark.accent);
    Look.reset();
    lookRegistry.clear();
  });
}
