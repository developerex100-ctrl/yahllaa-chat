// Owner decision 2026-11-10: banners show in the rooms list and the live list only. Nobody fills any other place with them, so a screen that
// reads such a place is a dead screen: the old in-room carousel asked `room.slots_load` and drew `room.slot_active`, `room.slot_event_item`,
// `room.slot_index` and `room.slot_change_index`, and nothing answered them. No `room.slot*` name may come back in the room's code.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no file of the room names a room.slot* place', () {
    final offenders = <String>[];
    for (final entity in Directory('lib/src/features/room').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsStringSync().replaceAll('\r\n', '\n').split('\n');
      for (var i = 0; i < lines.length; i++) {
        if (RegExp(r'''['"]room\.slot''').hasMatch(lines[i])) {
          offenders.add('${entity.path.replaceAll(r'\', '/')} @${i + 1}');
        }
      }
    }

    expect(offenders, isEmpty, reason: 'banners are in the rooms list and the live list only; these read a place nobody fills');
  });

  test('the old in-room carousel files are gone', () {
    expect(File('lib/src/features/room/room_event_slide.dart').existsSync(), isFalse);
    expect(File('lib/src/features/room/presentation/component/widgets/room_events_sheet.dart').existsSync(), isFalse);
  });
}
