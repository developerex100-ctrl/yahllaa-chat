import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// app#339 card A: the three lucky-gift blocs are the gift feature's to
/// register (its module does); the room's module only resolves them through the
/// container, so the room names no gift bloc class.
void main() {
  test('room_module registers no lucky-gift bloc', () {
    final src = File('lib/src/features/room/room_module.dart')
        .readAsStringSync();
    for (final name in [
      'LuckyGiftBannerBloc',
      'LuckyGiftBannerForReciverBloc',
      'LuckyGiftAnaimationManagerBloc',
    ]) {
      expect(src.contains(name), isFalse, reason: '$name belongs to gift_module');
    }
  });
}
