import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Future<List<String>> _violations(String feature) async {
  for (final py in const ['python3', 'python', 'py']) {
    try {
      final r = await Process.run(py, ['tools/ui_kit_guard.py', '--feature', feature, '--json']);
      return (jsonDecode((r.stdout as String).trim()) as List).map((e) => '${e['file']}:${e['line']} ${e['rule']}').toList().cast<String>();
    } on ProcessException {
      continue;
    }
  }
  throw StateError('no python on the PATH');
}

void main() {
  for (final feature in const ['chats', 'messages', 'groups', 'channels']) {
    test('$feature has zero raw widgets, colours and sizes outside the kit', () async {
      expect(await _violations(feature), isEmpty);
    });
  }
}
