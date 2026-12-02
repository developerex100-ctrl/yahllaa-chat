// «X entered the room» is built in _buildCommentBody, which decides
// the row before the message body is ever asked for. The same check inside
// _buildMessageBody was dead (never reached for a joinRoom message) and is
// gone, in both chat lists.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// [name] is the method's name; the return type is not part of the rule (the room's comment builder returns a Widget, the live one a Padding).
String _method(String src, String name) {
  final found = RegExp(r'\n  (Padding|Widget) ' + name + r'\(').firstMatch(src);
  expect(found, isNotNull, reason: name);
  final start = found!.start;
  var depth = 0;
  // the body starts after the parameter list is closed: a method with named parameters has a `{` inside it
  var parens = 0;
  var i = src.indexOf('(', start);
  for (; i < src.length; i++) {
    if (src[i] == '(') parens++;
    if (src[i] == ')' && --parens == 0) break;
  }
  i = src.indexOf('{', i);
  final from = i;
  for (; i < src.length; i++) {
    if (src[i] == '{') depth++;
    if (src[i] == '}') {
      depth--;
      if (depth == 0) return src.substring(from, i + 1);
    }
  }
  fail('unbalanced $name');
}

void main() {
  // file, and the method that draws the comment line: the room's _buildCommentBody only wraps the look around _commentBody
  const files = {
    'chat': ('lib/src/features/room/presentation/component/messages/messages_view.dart', '_commentBody'),
    'live': ('lib/src/features/live/presentation/component/messages/live_messages_view.dart', '_buildCommentBody'),
  };
  for (final e in files.entries) {
    test('${e.key}: the entry line is built by _buildCommentBody only', () {
      final src = File(e.value.$1).readAsStringSync();
      final comment = _method(src, e.value.$2);
      final body = _method(src, '_buildMessageBody');
      expect(comment, contains('contains("joinRoom")'));
      expect(comment, contains('entranceEnteredLine('));
      expect(body, isNot(contains('joinRoom')));
      expect(body, isNot(contains('entranceEnteredLine')));
      expect(RegExp('entranceEnteredLine').allMatches(src).length, 1,
          reason: 'one place builds the line');
    });
  }
}
