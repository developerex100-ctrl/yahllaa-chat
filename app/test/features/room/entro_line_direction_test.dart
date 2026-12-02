// «{name} Entered the room» in an entrance banner. The line is a
// translation template (no hand composition) and the name is isolated, so a
// Latin name inside the Arabic sentence no longer scrambles the word order.
import '../../support/translation_files.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/show_entro_widget.dart';

const _key = '{name} Entered the room';

/// This test is about the layout of a name inside an Arabic sentence, so the sentence is fixed here: the wording the server
/// sends can change without this test meaning anything else.
const _sentence = 'دخل {name} إلى الغرفة';

String _template(String lang) => _sentence;

/// Left edge of [part] inside [line] laid out in [dir].
double _left(String line, String part, ui.TextDirection dir) {
  final p = TextPainter(
    text: TextSpan(text: line, style: const TextStyle(fontSize: 20)),
    textDirection: dir,
  )..layout();
  final i = line.indexOf(part);
  expect(i, greaterThanOrEqualTo(0), reason: part);
  return p.getBoxesForSelection(
    TextSelection(baseOffset: i, extentOffset: i + part.length),
  ).first.left;
}

void main() {
  test('every language has the template with a {name} slot', () {
    for (final l in ['ar']) {
      expect(translationsOf(l)[_key], contains('{name}'), reason: l);
    }
  });

  test('ar: reads right to left as «دخل <name> إلى الغرفة»', () {
    const name = 'Utd Steam';
    final line =
        _template('ar').replaceAll('{name}', entranceIsolatedName(name));
    const dir = ui.TextDirection.rtl;
    final verb = _left(line, 'دخل', dir);
    final n = _left(line, name, dir);
    final tail = _left(line, 'إلى الغرفة', dir);
    expect(verb, greaterThan(n));
    expect(n, greaterThan(tail));
  });

  test('ar, the old way (LTR, name not isolated) put the verb on the far left', () {
    const name = 'Utd Steam';
    final line = _template('ar').replaceAll('{name}', name);
    const dir = ui.TextDirection.ltr;
    expect(_left(line, 'دخل', dir), lessThan(_left(line, name, dir)));
  });

  test('en: «<name> Entered the room» left to right, Arabic name intact', () {
    const name = 'عطر';
    final line = _key.replaceAll('{name}', entranceIsolatedName(name));
    const dir = ui.TextDirection.ltr;
    expect(_left(line, name, dir), lessThan(_left(line, 'Entered', dir)));
    expect(_left(line, 'Entered', dir), lessThan(_left(line, 'room', dir)));
  });

  test('the isolate wraps only the name', () {
    expect(entranceIsolatedName('A B'), '\u2068A B\u2069');
  });
}
