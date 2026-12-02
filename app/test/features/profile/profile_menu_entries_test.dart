import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const dir = 'lib/src/features/profile/presentation/profile/view';

  test('base profile screens read profileMenuEntries, no hard-coded medals', () {
    // profile_screen.dart hands the menu to the cards: the cards read the entries.
    for (final f in [
      'lib/src/features/layout/presentation/menu/menu_grid_card.dart',
      'lib/src/features/layout/presentation/menu/menu_rows_slot.dart',
    ]) {
      final s = File(f).readAsStringSync();
      expect(
          s.contains('profileMenuEntries.visible()') ||
              s.contains('profileMenuEntriesAt('),
          isTrue,
          reason: f);
      expect(s.contains('medalsScreen'), isFalse, reason: f);
    }
    expect(File('$dir/profile_screen.dart').readAsStringSync().contains('medalsScreen'), isFalse);
  });
}
