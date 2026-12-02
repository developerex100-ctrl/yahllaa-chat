import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/gift/domain/gift_affordability.dart';

/// Send with nobody picked. The button must LOOK disabled and a tap
/// must still explain itself instead of doing nothing.
void main() {
  test('no recipient dims Send', () {
    expect(giftSendLooksDisabled(isDownloading: false, recipientCount: 0),
        isTrue);
  });

  test('a recipient and no download leaves Send enabled', () {
    expect(giftSendLooksDisabled(isDownloading: false, recipientCount: 1),
        isFalse);
  });

  test('a download in flight dims Send even with a recipient', () {
    expect(
        giftSendLooksDisabled(isDownloading: true, recipientCount: 2), isTrue);
  });

  test('the sheet wires the dim state and keeps the tap toast', () {
    final src = File(
      'lib/src/features/gift/presentation/view/component/normal_gift/'
      'gift_bottom_bar.dart',
    ).readAsStringSync().replaceAll(RegExp(r'\s+'), ' ');
    expect(src, contains('giftSendLooksDisabled('));
    expect(src,
        contains('if (GiftUser.userSelected .value.isEmpty) { AppToast.error('));
    expect(src, contains('GiftStrings.noUsersSelected .tr()'));
  });
}
