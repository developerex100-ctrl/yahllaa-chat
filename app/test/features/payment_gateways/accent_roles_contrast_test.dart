import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';

import 'dart_source_calls.dart';

/// The payment screens do not paint with the raw `ColorManager.primary` as a line or an ink.
///
/// The accent is a free choice of the panel (a loud yellow, a white, a black, the colour of the page): drawn as the border of a radio, the
/// ink of a button title or the icon of a row it is 1.0:1 against the page on the look where it is the page's own colour. The kit has the
/// answers: `AppRole.primaryEdge` (a line or a mark: the accent itself while it shows, a moved one at 3:1 when it does not),
/// `AppRole.actionInk` (the ink of an action on a surface: the accent's own hue, darkened or lightened until it reads) or
/// `ColorManager.readableInk(AppRole.accent, surfaces)` (an ink the kit has no role for: the accent while it reads, a black/white/grey when it does not),
/// and for a FILL the ink on it is `AppRole.onAccent` (the panel's `on_primary`, 4.5:1 on the accent).
///
/// Every place that drew the raw colour is listed with the expression it holds now and the surfaces it sits on; the list is read against the
/// source (so a site that goes back to `ColorManager.primary`, or to any other expression, fails) and each expression is measured on every
/// look of fixtures/panel_looks.json: the eleven identities the server's PanelPalette tests use (the shipped one, red, yellow on cream, a loud
/// yellow, black, white on white, a grey page...), each in its light and its dark look = 22 looks, with all 58 roles PanelPalette::compute gives.
///
/// PAYMENT_FEATURES_SRC points at another `lib/src/features` (the red-on-the-parent runs read the files of the parent commit).
const double _graphic = 3.0;
const double _text = 4.5;

/// The raw accent as a line or an ink: `ColorManager.primary`, not `ColorManager.primaryText`/`primaryDark`.
final _rawPrimary = RegExp(r'ColorManager\.primary(?!\w)');

String _flat(String s) => s.replaceAll(RegExp(r'\s+'), ' ');

enum _How {
  /// a line, a ring or a mark: 3:1 on each surface
  graphic,

  /// the ink of a text: 4.5:1 on each surface
  text,

  /// the ink on a fill: 4.5:1 on the fill itself
  onFill,
}

class _Site {
  const _Site(this.file, this.code, this.how, this.colour, [this.surfaces]);

  /// the file name the site is in
  final String file;

  /// the expression as the source holds it (whitespace is not compared)
  final String code;
  final _How how;

  /// the colour the expression gives in the look in force
  final Color Function() colour;

  /// the surfaces it is read on, in the look in force (null: the fill the ink is on, for [_How.onFill], is AppRole.accent)
  final List<Color> Function()? surfaces;
}

List<Color> _pages() => [ColorManager.scaffoldBg, ColorManager.scaffoldBgAlt, ColorManager.surfaceCardColor, ColorManager.sheetBg];


final List<_Site> _sites = [
  _Site('tab_bar_view_body.dart', 'RefreshIndicator( color: AppRole.primaryEdge,', _How.graphic, () => AppRole.primaryEdge, _pages),
  _Site('communication_button_body.dart', 'borderColor: AppRole.primaryEdge,', _How.graphic, () => AppRole.primaryEdge, _pages),
  _Site(
    'communication_button_body.dart',
    'titleColor: AppRole.actionInk,',
    _How.text,
    () => AppRole.actionInk,
    () => [AppRole.surface, ColorManager.scaffoldBg, ColorManager.scaffoldBgAlt],
  ),
  _Site('withdrawal_button_body.dart', 'backgroundColor: AppRole.accent, titleColor: AppRole.onAccent,', _How.onFill, () => AppRole.onAccent),
  _Site('save_button_body.dart', 'backgroundColor: AppRole.accent, titleColor: AppRole.onAccent,', _How.onFill, () => AppRole.onAccent),
];

void _useLook(Map<String, dynamic> identity, {required bool dark, required String name}) {
  PanelColors.install({'version': name, 'light': identity['light'], 'dark': identity['dark']});
  AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
  addTearDown(() => AppThemeMode.setForTest(null));
}

/// What is wrong with [sites] in the look in force: one text per reading under its floor.
List<String> _failures(Iterable<_Site> sites) {
  final out = <String>[];
  for (final s in sites) {
    final ink = s.colour();
    switch (s.how) {
      case _How.onFill:
        final ratio = ColorManager.contrastRatio(ink, AppRole.accent);
        if (ratio < _text) out.add('${s.file} `${s.code}`: the ink on the accent ${ratio.toStringAsFixed(2)}:1');
      case _How.graphic || _How.text:
        final floor = s.how == _How.text ? _text : _graphic;
        for (final surface in s.surfaces!()) {
          final ratio = ColorManager.contrastRatio(ink, surface);
          if (ratio < floor) out.add('${s.file} `${s.code}`: ${ratio.toStringAsFixed(2)}:1 on #${(surface.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')} (needs $floor)');
        }
    }
  }
  return out;
}

void main() {
  final looks = jsonDecode(File('test/features/payment_gateways/fixtures/panel_looks.json').readAsStringSync()) as Map<String, dynamic>;
  final sources = paymentSources();

  String sourceOf(String file) {
    final path = sources.keys.where((p) => p.endsWith('/$file')).toList();
    expect(path, hasLength(1), reason: '$file is one file of the payment features');
    return _flat(sources[path.single]!);
  }

  group('the files are the right ones', () {
    test('the eleven identities come with every role, in both looks (22 looks)', () {
      expect(looks.length, 11);
      for (final e in looks.entries) {
        for (final look in ['light', 'dark']) {
          final roles = (e.value[look] as Map).keys;
          expect(roles, hasLength(58), reason: '${e.key} $look');
          expect(roles, containsAll(['primary', 'primary_edge', 'on_primary', 'text', 'background', 'background_alt', 'card', 'scrim']));
        }
      }
    });

    test('the sites are found: 5 places that drew the raw accent, all in the payment features', () {
      expect(_sites.length, 5);
      for (final s in _sites) {
        expect(sourceOf(s.file), contains(_flat(s.code)), reason: '${s.file} does not hold `${s.code}`');
      }
    });

    test('no payment source is left with the raw ColorManager.primary', () {
      final left = <String>[];
      sources.forEach((path, source) {
        for (final m in _rawPrimary.allMatches(source)) {
          left.add('$path:${lineOf(source, source.substring(m.start))}');
        }
      });
      expect(left, isEmpty);
    });
  });

  for (final id in looks.entries) {
    for (final dark in [false, true]) {
      test('${id.key} ${dark ? 'dark' : 'light'}: every line, ring, icon and ink the payment screens draw with the accent reads (3:1 / 4.5:1)', () {
        _useLook(id.value as Map<String, dynamic>, dark: dark, name: id.key);
        // what is measured is what the source says: a site whose code is not the listed expression is a failure of this look too
        final unread = [for (final s in _sites) if (!sourceOf(s.file).contains(_flat(s.code))) '${s.file} does not hold `${s.code}`'];
        expect([...unread, ..._failures(_sites)], isEmpty);
      });
    }
  }

  group('the measure is proved on what it must catch and what it must let through', () {
    void look(String name, bool dark) => _useLook(looks[name] as Map<String, dynamic>, dark: dark, name: name);

    test('the raw accent is not a line: 1.0:1 on the loud yellow and the white look (the shape that was in the files)', () {
      look('loud_yellow', false);
      final bad = _failures([_Site('x.dart', 'raw', _How.graphic, () => ColorManager.primary, _pages)]);
      expect(bad, isNotEmpty);
      expect(bad.join('\n'), contains('1.01:1'));
      look('white_on_white', false);
      expect(_failures([_Site('x.dart', 'raw', _How.graphic, () => ColorManager.primary, _pages)]), isNotEmpty);
    });

    test('the raw accent is not an ink either (the communication button title)', () {
      look('red_all', false);
      expect(_failures([_Site('x.dart', 'raw', _How.text, () => ColorManager.primary, _pages)]), isNotEmpty);
    });

    test('the accent text role of the kit reads 4.5:1 on every look of the set (it fell under on one before amira/kit-last; it reads now, and the action ink of the kit is the own ink of the accent on a surface)', () {
      var worst = 99.0;
      for (final id in looks.entries) {
        for (final dark in [false, true]) {
          _useLook(id.value as Map<String, dynamic>, dark: dark, name: id.key);
          for (final s in _pages()) {
            final r = ColorManager.contrastRatio(AppRole.accentText, s);
            if (r < worst) worst = r;
          }
        }
      }
      expect(worst, greaterThanOrEqualTo(_text));
    });

    test('the edge of the accent keeps the accent itself where it shows (the shipped look) and moves it where it does not', () {
      look('app_go_default', false);
      expect(AppRole.primaryEdge, AppRole.accent);
      look('loud_yellow', false);
      expect(AppRole.primaryEdge, isNot(AppRole.accent));
      expect(ColorManager.contrastRatio(AppRole.primaryEdge, ColorManager.scaffoldBg), greaterThanOrEqualTo(_graphic));
    });

    test('the ink on a fill is the panel on_primary: 4.5:1 on the accent on every look; the old inkOn pick was the same colour only by luck', () {
      for (final id in looks.entries) {
        for (final dark in [false, true]) {
          _useLook(id.value as Map<String, dynamic>, dark: dark, name: id.key);
          expect(ColorManager.contrastRatio(AppRole.onAccent, AppRole.accent), greaterThanOrEqualTo(_text), reason: '${id.key} $dark');
        }
      }
    });

    test('the scan reads `ColorManager.primary` and not the names that start the same', () {
      expect(_rawPrimary.hasMatch('color: ColorManager.primary,'), isTrue);
      expect(_rawPrimary.hasMatch('ColorManager.inkOn(ColorManager.primary)'), isTrue);
      expect(_rawPrimary.hasMatch('ColorManager.primaryText'), isFalse);
      expect(_rawPrimary.hasMatch('ColorManager.primaryDark'), isFalse);
      expect(_rawPrimary.hasMatch('AppRole.primaryEdge'), isFalse);
    });

    test('a site that goes back to the raw accent fails the source read', () {
      final real = sourceOf('communication_button_body.dart');
      final mutated = real.replaceFirst('borderColor: AppRole.primaryEdge,', 'borderColor: ColorManager.primary,');
      expect(mutated, isNot(real));
      expect(mutated, isNot(contains(_flat(_sites.firstWhere((s) => s.file == 'communication_button_body.dart').code))));
      expect(_rawPrimary.hasMatch(mutated), isTrue);
    });
  });
}
