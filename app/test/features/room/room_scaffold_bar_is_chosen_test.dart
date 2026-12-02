import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// AppScaffold draws a top bar unless it is told not to (showAppBar defaults to true), where the Scaffold it replaced drew none. So every
/// AppScaffold( in the rooms' features says what its bar is: an appBar, a title/titleWidget, or showAppBar: false. A call that says nothing
/// shows an empty bar over the room.
void main() {
  test('every AppScaffold of the room features chooses its top bar', () {
    final roots = Directory('lib/src/features').listSync().whereType<Directory>().where((d) {
      final n = d.uri.pathSegments.where((s) => s.isNotEmpty).last;
      return n == 'room' || n.startsWith('room_') || n == 'music';
    });
    final silent = <String>[];
    for (final root in roots) {
      for (final f in root.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        final src = f.readAsStringSync();
        for (final m in RegExp(r'(?<![\w.])AppScaffold\(').allMatches(src)) {
          final args = _topLevelArgs(src, m.end);
          final chosen = args.any((a) => RegExp(r'^(appBar|title|titleWidget|showAppBar)\s*:').hasMatch(a));
          if (!chosen) silent.add('${f.path.replaceAll(r'\', '/')}:${src.substring(0, m.start).split('\n').length}');
        }
      }
    }
    expect(silent, isEmpty, reason: 'AppScaffold with no appBar, title or showAppBar: false draws an empty bar');
  });

  test('the four screens that had no bar say showAppBar: false', () {
    for (final p in [
      'lib/src/features/room/engine/input_board.dart',
      'lib/src/features/room/presentation/home/view/home_page.dart',
      'lib/src/features/room/presentation/home_rooms/view/rooms_sticky_home.dart',
      'lib/src/features/room/presentation/room_handler/room_handler_screen.dart',
    ]) {
      expect(File(p).readAsStringSync(), contains('showAppBar: false'), reason: p);
    }
  });
}

/// The named arguments written directly inside the call that opens just before [from] (nested brackets skipped).
List<String> _topLevelArgs(String src, int from) {
  final out = <String>[];
  var depth = 1;
  var start = from;
  for (var i = from; i < src.length && depth > 0; i++) {
    final c = src[i];
    if (c == '(' || c == '[' || c == '{') {
      depth++;
    } else if (c == ')' || c == ']' || c == '}') {
      depth--;
      if (depth == 0) out.add(src.substring(start, i).trim());
    } else if (c == ',' && depth == 1) {
      out.add(src.substring(start, i).trim());
      start = i + 1;
    }
  }
  return out;
}
