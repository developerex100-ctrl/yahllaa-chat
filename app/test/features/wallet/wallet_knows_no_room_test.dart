import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The wallet knows no room and no PK (owner, 2026-11-06). The look the rooms asked of the spend dialog (`fixedPalette` / `roomStyle`), the
/// rows about the room spends in SPENDING-CONFIRMATION.md and the room screens of the shots are gone: a feature that names another one cannot be
/// installed alone. A feature that wants its own look for the spend dialog says so with its own call, in its own files.
void main() {
  final word = RegExp(r'(?<![A-Za-z])rooms?(?![A-Za-z])|room_|غرف|\bpk\b|fixedPalette|roomStyle', caseSensitive: false);
  const self = 'test/features/wallet/wallet_knows_no_room_test.dart';

  test('no file of the wallet, in lib or in test, names a room or a PK', () {
    final hits = <String>[];
    for (final root in ['lib/src/features/wallet', 'test/features/wallet']) {
      for (final f in Directory(root).listSync(recursive: true).whereType<File>()) {
        final path = f.path.replaceAll('\\', '/');
        if (path == self || !RegExp(r'\.(dart|md|yaml|json)$').hasMatch(path)) continue;
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (word.hasMatch(lines[i])) hits.add('$path:${i + 1} ${lines[i].trim()}');
        }
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });

  test('the three spend places read no look from the caller', () {
    final places = File('lib/src/features/wallet/spend/wallet_spend_places.dart').readAsStringSync();
    expect(places, isNot(contains('fixedPalette')));
    final dialog = File('lib/src/features/wallet/spend/spend_confirm_dialog.dart').readAsStringSync();
    expect(dialog, isNot(contains('fixedDark')));
  });
}
