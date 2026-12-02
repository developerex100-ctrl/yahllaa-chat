import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no moment file reaches into the games feature', () {
    final hits = Directory('lib/src/features/moment')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => RegExp(r"features/games/|\.\./games/|games/presentation")
            .hasMatch(f.readAsStringSync()))
        .map((f) => f.path)
        .toList();
    expect(hits, isEmpty);
  });

  test('the page draws its extra tabs from the core registry', () {
    final s = File('lib/src/features/moment/presentation/view/moment_page.dart')
        .readAsStringSync();
    expect(s, contains('momentPageTabs.visible()'));
    expect(s, contains('onEntered'));
  });
}
