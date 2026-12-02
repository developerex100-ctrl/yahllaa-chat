import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The ranking feature stands on its own: it imports the base (core) and itself, never the code of another feature.
/// Other features reach it through `ranking/api.dart` and add their boards through the `rankingTabs` slot.
void main() {
  test('no file under features/ranking imports another feature', () {
    final offenders = <String>[];
    for (final f in Directory('lib/src/features/ranking').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      for (final line in f.readAsLinesSync()) {
        final m = RegExp(r"package:general/src/features/([a-z_]+)/").firstMatch(line);
        if (line.trimLeft().startsWith('import') && m != null && m.group(1) != 'ranking') {
          offenders.add('${f.path}: $line');
        }
      }
    }
    expect(offenders, isEmpty);
  });

  test('the dead couples list of the home stars strip is gone', () {
    final entity = File('lib/src/features/ranking/domain/entities/top_rank_images_entity.dart').readAsStringSync();
    expect(entity.contains('TopCpEntity'), isFalse);
  });
}
