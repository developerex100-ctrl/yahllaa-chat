import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';

import 'dart_source_calls.dart';

/// The ID lines of the payment features read on every identity (>= 4.5:1, WCAG AA for text).
///
/// `PublicIdView` draws the ordinary ID line in `plainColor ?? textStyle.color ?? the secondary text`; until the colour of `textStyle`
/// counted, a call that handed one (`textPrimary` at 40%: 2.6:1 on the shipped light page) was drawn in the secondary text, and the day it
/// counts the ID shows in the colour the call asked for. So each call is held to BOTH readings: the old (`plainColor ?? secondary`) and
/// the new one, on every surface an ID line sits on (page, second page tier, card, sheet), in light and dark, for six identities
/// (fixtures/panel_identities.json: the role maps the server's PanelPalette computes for six panels: the shipped one, red, yellow on
/// cream, amber, a dark-first night and a pastel).
///
/// A colour is read from the source of the call, so only the roles an ID line may use are understood (text and secondary text, at full
/// strength or at an alpha); any other expression fails the test and says so, instead of passing unread.
const double _readable = 4.5;
const _dim = 'ColorManager.textPrimary.withValues(alpha: 0.4)';

/// The calls that draw an ordinary ID line: `PublicIdView(...)` and `DecoratedIdView(...)`, which hands its textStyle and plainColor on to it.
List<String> idLineCalls(String source) => [...callsTo(source, 'PublicIdView('), ...callsTo(source, 'DecoratedIdView(')];

/// The colour a `textStyle:` expression gives: the argument of `colorExt(...)` or the `color:` of a `TextStyle(...)`; null for none.
String? styleColour(String? style) {
  if (style == null) return null;
  final ext = style.indexOf('colorExt(');
  if (ext >= 0) {
    final open = ext + 'colorExt'.length;
    return style.substring(open + 1, closingBracket(style, open)).trim();
  }
  final lit = style.indexOf('TextStyle(');
  if (lit >= 0) {
    final open = lit + 'TextStyle'.length;
    return namedArguments(style.substring(lit, closingBracket(style, open) + 1))['color'];
  }
  return null;
}

final _known = <String, Color Function()>{
  'ColorManager.secondaryText': () => ColorManager.secondaryText,
  'ColorManager.textPrimary': () => ColorManager.textPrimary,
  'AppRole.textSecondary': () => AppRole.textSecondary,
  'AppRole.textPrimary': () => AppRole.textPrimary,
};

/// The colour of an expression in the palette in force. Only the text roles, at full strength or at an alpha.
Color colourOf(String expr) {
  final m = RegExp(r'^([\w.]+?)(?:\.withValues\(alpha:([\d.]+)\))?$').firstMatch(expr.replaceAll(RegExp(r'\s+'), ''));
  final role = m == null ? null : _known[m.group(1)];
  if (m == null || role == null) {
    throw StateError('an ID line is drawn in a colour this test does not read: `$expr` (understood: ${_known.keys.join(', ')})');
  }
  final alpha = m.group(2);
  return alpha == null ? role() : role().withValues(alpha: double.parse(alpha));
}

/// The surfaces an ID line of these features sits on, in the palette in force.
Map<String, Color> surfaces() => {
      'page': ColorManager.scaffoldBg,
      'second page tier': ColorManager.scaffoldBgAlt,
      'card': ColorManager.surfaceCardColor,
      'sheet': ColorManager.sheetBg,
    };

/// What is wrong with the ID lines of [source] in the palette in force: one text per reading and surface that falls under 4.5:1.
List<String> inkFailures(String source, String name) {
  final failures = <String>[];
  for (final call in idLineCalls(source)) {
    final where = '$name:${lineOf(source, call)}';
    final args = namedArguments(call);
    final plain = args['plainColor'];
    final style = styleColour(args['textStyle']);
    final readings = <String, Color>{
      'the old reading (plainColor ?? secondary text)': colourOf(plain ?? 'ColorManager.secondaryText'),
      'the new reading (plainColor ?? textStyle colour ?? secondary text)': colourOf(plain ?? style ?? 'ColorManager.secondaryText'),
    };
    for (final reading in readings.entries) {
      for (final surface in surfaces().entries) {
        final shown = Color.alphaBlend(reading.value, surface.value);
        final ratio = ColorManager.contrastRatio(shown, surface.value);
        if (ratio < _readable) failures.add('$where ${reading.key} on the ${surface.key}: ${ratio.toStringAsFixed(2)}:1');
      }
    }
  }
  return failures;
}

void useIdentity(Map<String, dynamic> identity, {required bool dark, required String name}) {
  PanelColors.install({'version': name, 'light': identity['light'], 'dark': identity['dark']});
  AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
  addTearDown(() => AppThemeMode.setForTest(null));
}

void main() {
  final identities = jsonDecode(File('test/features/payment_gateways/fixtures/panel_identities.json').readAsStringSync()) as Map<String, dynamic>;
  final sources = paymentSources();
  final calls = <String, int>{for (final e in sources.entries) e.key: idLineCalls(e.value).length}..removeWhere((_, n) => n == 0);

  group('the files are the right ones', () {
    test('the ID lines of the payment features are found (a scan that sees none proves nothing)', () {
      expect(calls.values.fold<int>(0, (a, b) => a + b), greaterThanOrEqualTo(4), reason: '$calls');
      for (final name in ['agency_wallet_home.dart', 'show_shipping_agency.dart', 'transaction_details_bottom_sheet.dart', 'card_shipping_agent.dart']) {
        expect(calls.keys.any((p) => p.endsWith('/$name')), isTrue, reason: 'no PublicIdView call in $name');
      }
    });

    test('six identities, each with both looks and the five roles an ID line needs', () {
      expect(identities.keys, containsAll(['default', 'red', 'yellow_cream', 'amber', 'night', 'pastel']));
      for (final e in identities.entries) {
        for (final look in ['light', 'dark']) {
          expect((e.value[look] as Map).keys, containsAll(['background', 'background_alt', 'card', 'text', 'text_secondary']), reason: '${e.key} $look');
        }
      }
    });
  });

  for (final id in identities.entries) {
    for (final dark in [false, true]) {
      test('${id.key} ${dark ? 'dark' : 'light'}: every ID line of the payment features reads (>= 4.5:1, both readings, every surface)', () {
        useIdentity(id.value as Map<String, dynamic>, dark: dark, name: id.key);
        final failures = <String>[];
        sources.forEach((path, source) => failures.addAll(inkFailures(source, path)));
        expect(failures, isEmpty);
      });
    }
  }

  group('the scan is proved on what it must catch and what it must let through', () {
    void shipped() => useIdentity(identities['default'] as Map<String, dynamic>, dark: false, name: 'default');

    test('40% of the text colour is under 4.5 (the shape that was in show_shipping_agency)', () {
      shipped();
      final bad = inkFailures(
        "PublicIdView(value: '1', textStyle: TextStyle(color: ColorManager.textPrimary.withValues(alpha: 0.4), fontSize: 12.sp))",
        'sample',
      );
      expect(bad, isNotEmpty);
      expect(bad.join('\n'), contains('2.61:1'));
    });

    test('the same 40% handed as plainColor fails under both readings', () {
      shipped();
      final bad = inkFailures("PublicIdView(value: '1', plainColor: ColorManager.textPrimary.withValues(alpha: 0.4))", 'sample');
      expect(bad.where((f) => f.contains('old reading')), isNotEmpty);
      expect(bad.where((f) => f.contains('new reading')), isNotEmpty);
    });

    test('a call with no colour, the secondary text, and the text at full strength pass', () {
      shipped();
      expect(inkFailures("PublicIdView(value: '1', textStyle: TextStyle(fontSize: 12.sp))", 'sample'), isEmpty);
      expect(inkFailures("PublicIdView(value: '1', plainColor: ColorManager.secondaryText)", 'sample'), isEmpty);
      expect(inkFailures("PublicIdView(value: '1', textStyle: context.titleLarge.colorExt(ColorManager.textPrimary))", 'sample'), isEmpty);
    });

    test('colorExt(...) is found with more chained after it, and a string with brackets does not unbalance the call', () {
      shipped();
      const call = r"PublicIdView(value: '${a.toString() ?? ''}', textStyle: context.bodyMedium.size(11).colorExt(ColorManager.textPrimary.withValues(alpha: 0.4)).w500)";
      expect(callsTo('x $call y', 'PublicIdView('), [call]);
      expect(styleColour(namedArguments(call)['textStyle']), 'ColorManager.textPrimary.withValues(alpha: 0.4)');
      expect(inkFailures(call, 'sample'), isNotEmpty);
    });

    test('DecoratedIdView hands its colours on to the ID line, so it is read too (its own `color` is the decoration, not the text)', () {
      shipped();
      expect(
        inkFailures("DecoratedIdView(value: '1', color: '#FF0000', textStyle: context.bodyMedium.colorExt(ColorManager.secondaryText), plainColor: ColorManager.secondaryText)", 'sample'),
        isEmpty,
      );
      final bad = inkFailures("DecoratedIdView(value: '1', color: '#FF0000', textStyle: context.bodyMedium.colorExt($_dim))", 'sample');
      expect(bad, isNotEmpty);
      expect(bad.join(' | '), contains('2.61:1'));
    });

    test('another widget whose name ends in PublicIdView( is not an ID line', () {
      expect(callsTo("final a = MyPublicIdView(value: '1'); final b = PublicIdView(value: '2');", 'PublicIdView('), ["PublicIdView(value: '2')"]);
    });

    test('a colour the test does not read is an error, not a pass', () {
      shipped();
      expect(() => inkFailures("PublicIdView(value: '1', plainColor: ColorManager.primary)", 'sample'), throwsStateError);
    });

    test('a look is judged on its own palette: the secondary text of the night identity is the one the fixture holds', () {
      useIdentity(identities['night'] as Map<String, dynamic>, dark: false, name: 'night');
      final hex = ((identities['night'] as Map)['light'] as Map)['text_secondary'] as String;
      expect(ColorManager.secondaryText, Color(int.parse('FF${hex.substring(1)}', radix: 16)));
      expect(inkFailures("PublicIdView(value: '1', plainColor: ColorManager.secondaryText)", 'sample'), isEmpty);
    });

    for (final file in ['show_shipping_agency.dart', 'agency_wallet_home.dart']) {
      test('the real $file, with the colour of each ID line put to a 40% text, fails', () {
        shipped();
        final path = sources.keys.firstWhere((p) => p.endsWith('/$file'));
        final real = sources[path]!;
        var mutated = real;
        for (final call in idLineCalls(real)) {
          final args = namedArguments(call);
          final plain = args['plainColor'];
          final style = styleColour(args['textStyle']);
          // the 40% goes where the call draws its colour from: plainColor if it has one, else the colour of its style, else a new plainColor
          const dim = 'ColorManager.textPrimary.withValues(alpha: 0.4)';
          final changed = plain != null
              ? call.replaceFirst('plainColor: $plain', 'plainColor: $dim')
              : style != null
                  ? call.replaceFirst(style, dim)
                  : call.replaceFirst('PublicIdView(', 'PublicIdView(plainColor: $dim, ');
          mutated = mutated.replaceFirst(call, changed);
        }
        expect(mutated, isNot(real), reason: 'the mutation changed nothing');
        expect(inkFailures(real, path), isEmpty, reason: 'the real file reads');
        expect(inkFailures(mutated, path), isNotEmpty);
      });
    }
  });
}
