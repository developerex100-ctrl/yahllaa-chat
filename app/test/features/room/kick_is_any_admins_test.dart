import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Owner decision 11-27: muting, pulling someone off a seat and kicking from the room are any admin's (the kit gives them to every admin and its engine protects
/// them by role); the fine powers stay for what only our server does. So the two profile menus do not hide the kick behind a fine power.
void main() {
  lockIsAnyAdminsTests();
  for (final f in ['new_profile_permission_menu.dart', 'profile_permission_menu.dart']) {
    test('$f does not gate the kick on a fine power', () {
      final src = File('lib/src/features/room/presentation/component/profile/component/$f').readAsStringSync();
      expect(src, isNot(contains('RoomAdminPermissions')));
      expect(src, isNot(contains('kickFromRoom')));
    });
  }
}

void lockIsAnyAdminsTests() {
  test('the seat sheet lets the owner and any admin lock a seat (no fine power)', () {
    final src = File('lib/src/features/room/presentation/component/widgets/seat_options_sheet.dart').readAsStringSync();
    expect(src, isNot(contains('RoomAdminPermissions.lockSeats')));
  });
}
