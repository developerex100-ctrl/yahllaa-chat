import 'package:general/src/core/ui/legacy_colors.dart';
import 'package:general/src/features/room/room_colors.dart';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/ui/color_manager.dart';

/// Every sheet opened inside a room paints PinnedColors.sheet (translucent
/// black, like the tools tiles) through the ONE roomSheetDecoration helper --
/// never a white card or the page fill.
const _roomSheets = [
  'lib/src/features/room_backgrounds/presentation/view/theme_dialog.dart',
  'lib/src/features/room/presentation/banned_users/view/banned_users_page.dart',
  'lib/src/features/room/presentation/component/widgets/seat_options_sheet.dart',
  'lib/src/features/room/presentation/invite_to_mic/invite_to_mic_screen.dart',
];

void main() {
  test('the room sheet surface is translucent near-black', () {
    final d = RoomColors.roomSheetDecoration(radius: 12);
    expect(d.color, PinnedColors.sheet);
    expect(d.color!.a, lessThan(1.0));
    expect(d.color!.computeLuminance(), lessThan(0.05));
    expect(d.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(12)));
  });

  for (final path in _roomSheets) {
    test('$path paints the shared room-sheet surface', () {
      final src = File(path).readAsStringSync();
      expect(src, contains('RoomColors.roomSheetDecoration('));
      for (final banned in [
        'PinnedColors.card',
        'ColorManager.sheetBg',
        'ColorManager.white,\n        borderRadius',
      ]) {
        expect(src.contains(banned), isFalse, reason: '$path uses $banned');
      }
    });
  }
}
