// An entrance SVGA whose wabble has no key map (no avatar/text slots)
// used to `return` before `forward()`, leaving the animation frozen on frame 0
// and EntroSignal never reset, so the banner stayed on screen. A missing
// movie must also clear the signal.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final src = File(
          'lib/src/features/room/engine/entrance_banner_view.dart')
      .readAsStringSync();
  final body = src.substring(src.indexOf('void _loadAnimation() async'));

  test('no return can fire between reading the key map and forward()', () {
    final from = body.indexOf("widget.keyMap");
    final to = body.indexOf('_controller.forward()');
    expect(from, greaterThan(0));
    expect(to, greaterThan(from));
    final between = body.substring(from, to);
    expect(RegExp(r'return').hasMatch(between), isFalse,
        reason: 'an early return here (e.g. on an empty key map) leaves the '
            'SVGA frozen on frame 0 and EntroSignal never cleared');
    expect(between, isNot(contains('keyMap.isEmpty')));
  });

  test('a movie that fails to load clears the entrance signal', () {
    final nullBranch =
        RegExp(r'if \(videoItem == null\) \{([\s\S]*?)\}').firstMatch(body)!;
    expect(nullBranch.group(1), contains('widget.onFinished?.call()'));
  });
}
