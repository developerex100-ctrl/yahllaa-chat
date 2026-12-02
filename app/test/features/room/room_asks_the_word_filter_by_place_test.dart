// The room asks the word filter one way: TypedTextCheck.allows (the place `word_filter.check`). It imports no word-filter component, and its feature file does not list one.
// (The chat is not filtered: owner decision 11-21; the room, the live, the profile, the reels and the moments are.)
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final room = Directory('lib/src/features/room');

  test('no file of the room imports the word filter component', () {
    final offenders = <String>[];
    for (final f in room.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      if (f.readAsStringSync().contains('components/word_filter/')) offenders.add(f.path);
    }
    expect(offenders, isEmpty, reason: 'the room asks TypedTextCheck, it does not reach into the component');
  });

  test('the room feature does not list the word filter among its components', () {
    final yaml = File('lib/src/features/room/feature.yaml').readAsStringSync();
    final line = yaml.split('\n').firstWhere((l) => l.startsWith('components:'));
    expect(line, isNot(contains('word_filter')));
  });

  test('the message input and the room name filter ask TypedTextCheck, each with its own field', () {
    final input = File('lib/src/features/room/engine/message_input.dart').readAsStringSync();
    expect(input, contains("TypedTextCheck.allows(message, field: 'message')"));
    final name = File('lib/src/features/room/room_text_filter.dart').readAsStringSync().replaceAll('\r\n', '\n');
    expect(name, contains('TypedTextCheck.allows(text, field: field)'));
    expect(name, isNot(contains("'allowsIn'")), reason: 'no second copy of the allowsIn / allows logic');
  });
}
