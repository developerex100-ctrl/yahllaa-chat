// The room's card says who is inside; entering the room keeps that for the header (prepareRoomData), for the room it names.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:general/src/features/room/presentation/room_runtime_impl.dart';

void main() {
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('card_visitors_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    // Windows keeps the box's files locked for a moment after the close (and the other test processes running in parallel hold theirs): the
    // delete is tried again, and a directory that still cannot go is the OS's temp dir to clear, not a failure of this test.
    for (var attempt = 1; attempt <= 6; attempt++) {
      try {
        if (tmp.existsSync()) tmp.deleteSync(recursive: true);
        return;
      } on FileSystemException {
        await Future<void>.delayed(Duration(milliseconds: 150 * attempt));
      }
    }
  });

  test('prepareRoomData keeps the card count and faces for that room', () {
    RoomData.instance.cardVisitors = null;
    RoomRuntimeImpl().prepareRoomData(const RoomEntity(id: 31, ownerId: 4, name: 'R', visitorsCount: 17, visitorsImages: ['a.png', 'b.png']));

    final card = RoomData.instance.cardVisitors!;
    expect(card.roomId, 31);
    expect(card.count, 17);
    expect(card.images, ['a.png', 'b.png']);
  });

  test('a card with no count or faces keeps zero and none, not the last room\'s', () {
    RoomData.instance.cardVisitors = (roomId: 99, count: 5, images: const ['old.png']);
    RoomRuntimeImpl().prepareRoomData(const RoomEntity(id: 32, ownerId: 4, name: 'R'));

    final card = RoomData.instance.cardVisitors!;
    expect(card.roomId, 32);
    expect(card.count, 0);
    expect(card.images, isEmpty);
  });
}
