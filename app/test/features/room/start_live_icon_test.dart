
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/ui/app_tokens.dart';
import 'package:general/src/core/ui/color_manager.dart';
import 'package:general/src/core/ui/panel_colors.dart';
import 'package:general/src/features/live/presentation/widgets/start_live_icon.dart';
import 'package:general/src/features/live/live_assets.dart';

/// The owner's camera in the app's colours: three colours from the tokens (no colour in the Dart), and two icons in
/// different colours on one screen each keep their own.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<String> template() => rootBundle.loadString(LiveAssets.startLive);

  test('the asset carries only the three placeholders, and every one is replaced', () async {
    final raw = await template();
    expect(raw, contains('#FFD93A'));
    expect(raw, contains('#FF2D0A'));
    final out = StartLiveIcon.colorize(raw,
        accent: const Color(0xFF112233), accentEnd: const Color(0xFF445566), mark: const Color(0xFF778899));
    expect(out, isNot(contains('#FFD93A')));
    expect(out, isNot(contains('#FF2D0A')));
    expect(out, isNot(contains('#FFFFFF')));
    expect(out, contains('#112233'));
    expect(out, contains('#445566'));
    expect(out, contains('#778899'));
  });

  test('the gradient id differs with the colours', () async {
    final raw = await template();
    final a = StartLiveIcon.colorize(raw, accent: Colors.red, accentEnd: Colors.blue, mark: Colors.white);
    final b = StartLiveIcon.colorize(raw, accent: Colors.green, accentEnd: Colors.blue, mark: Colors.white);
    String id(String s) => RegExp(r'<linearGradient id="([^"]+)"').firstMatch(s)!.group(1)!;
    expect(id(a), isNot(id(b)));
    expect(a, contains('url(#${id(a)})'));
    expect(a, isNot(contains('url(#g)')));
  });

  testWidgets('two icons in two colours on one screen each carry their own colour and their own gradient', (tester) async {
    final raw = (await tester.runAsync(template))!;
    final red = StartLiveIcon.colorize(raw, accent: const Color(0xFFFF0000), accentEnd: const Color(0xFFAA0000), mark: Colors.white);
    final blue = StartLiveIcon.colorize(raw, accent: const Color(0xFF0000FF), accentEnd: const Color(0xFF0000AA), mark: Colors.white);
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Row(children: [
        SvgPicture.string(red, width: 40, height: 40),
        SvgPicture.string(blue, width: 40, height: 40),
      ]),
    ));
    final svgs = tester.widgetList<SvgPicture>(find.byType(SvgPicture)).toList();
    expect(svgs, hasLength(2));
    final docs = [for (final s in svgs) (s.bytesLoader as SvgStringLoader).provideSvg(null)];
    String id(String s) => RegExp(r'<linearGradient id="([^"]+)"').firstMatch(s)!.group(1)!;
    expect(docs[0], contains('#ff0000'));
    expect(docs[0], isNot(contains('#0000ff')));
    expect(docs[1], contains('#0000ff'));
    expect(docs[1], isNot(contains('#ff0000')));
    expect(id(docs[0]), isNot(id(docs[1])));
    expect(docs[0], contains('fill="url(#${id(docs[0])})"'));
    expect(docs[1], contains('fill="url(#${id(docs[1])})"'));
  });

  testWidgets('a dark header gets the coloured camera in the app colours, a light one the single-colour in its ink', (tester) async {
    await tester.runAsync(() async {
      await rootBundle.loadString(LiveAssets.startLive);
      await rootBundle.loadString(LiveAssets.startLiveMono);
    });
    Future<void> show(Color ink) async {
      await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: StartLiveIcon(ink: ink, size: 24.5)));
      await tester.runAsync(() async => await Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }

    await show(const Color(0xFFFFFFFF));
    var svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(svg.colorFilter, isNull, reason: 'coloured: no filter');
    final loader = svg.bytesLoader as SvgStringLoader;
    expect(loader.provideSvg(null), contains('#${AppRole.accent.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}'));

    await show(const Color(0xFF202020));
    svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(svg.colorFilter, const ColorFilter.mode(Color(0xFF202020), BlendMode.srcIn));
    expect(svg.width, 24.5);
  });

  group('in the app colours', () {
    tearDown(PanelColors.resetForTest);

    String hex(Color c) => c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2);

    test('the mark takes the ink laid on the accent and the far end takes the second colour', () async {
      PanelColors.install({
        'version': 'icon',
        'light': {'primary': '#C81E5A', 'secondary': '#336699', 'on_primary': '#102030'},
        'dark': {'primary': '#C81E5A', 'secondary': '#336699', 'on_primary': '#102030'},
      });
      final raw = await rootBundle.loadString(LiveAssets.startLive);
      final out = StartLiveIcon.appColored(raw);

      expect(ColorManager.palette.accentSecondary, isNotNull);
      expect(out, contains('stop-color="#${hex(AppRole.accent)}"'));
      expect(out, contains('stop-color="#${hex(ColorManager.palette.accentSecondary!)}"'));
      expect(hex(AppRole.onAccent), isNot('ffffff'), reason: 'a white ink would not tell the mark from the untouched placeholder');
      expect(out, contains('<circle cx="54.2" cy="24.2" r="3.1" fill="#${hex(AppRole.onAccent)}"/>'));
      expect(out, isNot(contains('#FFFFFF')));
    });

    test('with no second colour the far end is the accent a quarter darker', () {
      const accent = Color(0xFFC81E5A);
      final hsl = HSLColor.fromColor(accent);
      final deeper = StartLiveIcon.deeper(accent);
      expect(HSLColor.fromColor(deeper).lightness, closeTo(hsl.lightness * 0.75, 0.01));
      expect(HSLColor.fromColor(deeper).hue, closeTo(hsl.hue, 1.0));
    });
  });

  test('no home header of the voice rooms draws the camera any more: it is the broadcast page (owner 11-29)', () {
    for (final path in [
      'lib/src/features/room/presentation/home_rooms/view/rooms_sticky_home.dart',
      'lib/src/features/room/home_looks/mico/mico_header_bar.dart',
      'lib/src/features/room/home_looks/nuo/nuo_header_bar.dart',
      'lib/src/features/room/home_looks/snapy/snapy_header_bar.dart',
      'lib/src/features/room/home_looks/header_tabs/widgets/bar_games_header_bar.dart',
      'lib/src/features/room/home_looks/chip_filters/widgets/slim_header_bar.dart',
    ]) {
      expect(File(path).readAsStringSync(), isNot(contains('StartLiveIcon')), reason: path);
    }
  });

  test('alwaysColored draws the coloured camera on a dark ink too', () {
    expect(const StartLiveIcon(ink: Colors.black, size: 24).alwaysColored, isFalse);
    expect(const StartLiveIcon(ink: Colors.black, size: 24, alwaysColored: true).alwaysColored, isTrue);
  });

  test('monochrome is off unless a header asks for it, so every other header keeps the drawing that follows its ink', () {
    expect(const StartLiveIcon(ink: Colors.white, size: 24).monochrome, isFalse);
    expect(const StartLiveIcon(ink: Colors.white, size: 24, monochrome: true).monochrome, isTrue);
  });

  testWidgets('a light ink draws the coloured camera, and the single-colour one only when the header asks (monochrome)', (tester) async {
    Future<SvgPicture> drawn(bool monochrome) async {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: StartLiveIcon(ink: Colors.white, size: 24, monochrome: monochrome),
      ));
      for (var i = 0; i < 20 && find.byType(SvgPicture).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      return tester.widget<SvgPicture>(find.byType(SvgPicture));
    }

    expect((await drawn(false)).colorFilter, isNull, reason: 'the coloured drawing carries its own colours');
    await tester.pumpWidget(const SizedBox());
    expect((await drawn(true)).colorFilter, isNotNull, reason: 'the single-colour drawing is painted in the ink');
  });
}
