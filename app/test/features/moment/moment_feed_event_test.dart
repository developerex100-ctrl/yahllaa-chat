import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The feed event asks for the one feed: it carries only whether it starts over. A type or a user id it once carried were read by nothing
/// (the feed is one list), and a caller passing them made it look as if the old tabs still existed.
void main() {
  test('FetchMomentData carries isRefresh and nothing else', () {
    final source = File('lib/src/features/moment/presentation/bloc/moment_bloc/moment_event.dart').readAsStringSync();
    final body = RegExp(r'class FetchMomentData extends MomentEvent \{(.*?)\n\}', dotAll: true).firstMatch(source)!.group(1)!;
    expect(RegExp(r'final \w+\??\s+\w+;').allMatches(body).map((m) => m.group(0)).toList(), ['final bool? isRefresh;']);
  });

  test('nothing in the feature passes a type to the feed event', () {
    final hits = <String>[];
    for (final f in Directory('lib/src/features/moment').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      if (RegExp(r'FetchMomentData\([^)]*(type|userId):').hasMatch(f.readAsStringSync())) hits.add(f.path);
    }
    expect(hits, isEmpty);
  });
}
