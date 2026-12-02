import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The words of the rich texts under [root] that a tap reaches (a link, a phone number, an id), in order.
List<String> tappableTexts(WidgetTester tester, Finder root) {
  final found = <String>[];
  void collect(InlineSpan s) {
    if (s is TextSpan) {
      if (s.recognizer is TapGestureRecognizer && s.text != null) found.add(s.text!);
      s.children?.forEach(collect);
    }
  }

  for (final rich in tester.widgetList<RichText>(find.descendant(of: root, matching: find.byType(RichText)))) {
    collect(rich.text);
  }
  return found;
}
