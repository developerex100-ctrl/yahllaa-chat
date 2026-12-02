// The entrance signal can swap from one payload straight to another
// (no null in between). Without a key Flutter reuses the State, initState does
// not run, and the second entrance never starts. Both shells must key the
// widget on the payload.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final path in const [
    'lib/src/features/room/presentation/component/widgets/foreground_widget.dart',
    'lib/src/features/live/presentation/widgets/live_foreground_widget.dart',
  ]) {
    test('ShowEntroWidget is keyed on its payload in $path', () {
      final src = File(path).readAsStringSync();
      final call = RegExp(r'ShowEntroWidget\(([\s\S]*?)userIntroData: data')
          .firstMatch(src)!
          .group(1)!;
      expect(call, contains('key: ObjectKey(data)'));
    });
  }
}
