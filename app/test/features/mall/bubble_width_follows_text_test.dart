// The chat passes `width: screenWidth` to ImageViewWidget for the old
// stretched image. The nine-sliced bubble must NOT take that width, or a short
// message gets a bubble as wide as the row (a thin full-width strip). Only the
// NinePatchBubbleFrame call is checked.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the nine-patch bubble is sized by its text, not the caller width', () {
    final src = File(
            'lib/src/features/mall/presentation/component/chat_bubble_box.dart')
        .readAsStringSync();
    final call = RegExp(
            r'fileBuilder: \(file, plain\) => NinePatchBubbleFrame\(([\s\S]*?)\n\s*\),')
        .firstMatch(src)!
        .group(1)!;
    expect(call, isNot(contains('width:')));
    expect(call, contains('padding: textMargin'));
  });
}
