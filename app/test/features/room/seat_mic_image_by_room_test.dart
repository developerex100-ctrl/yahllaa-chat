import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/mic_image_store.dart';
import 'package:general/src/features/room/room_mode_meta.dart';
import 'package:general/src/features/room/presentation/component/seat_config/empty_seat_widget.dart';
import 'package:general/src/features/room/presentation/component/seat_config/locked_seat_widget.dart';
import 'package:general/src/features/room/room.dart';

/// The seat a room wears (`room.mic_images` = {open, close} in its payload, the owner's seat product) is what every seat of THAT room draws;
/// a room with none draws the general pictures (the mode's, the global one) or the bundle, as before.
const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

void main() {
  late Directory tmp;
  final fetched = <String>[];

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_seat_mic_room_test');
    Hive.init('${tmp.path}/hive');
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() async {
    await Hive.box(KeysManager.USER_BOX).clear();
    fetched.clear();
    MicImageStore.resetRoomSeats();
    EndPoints.setStorageBaseUrl('https://cdn.example/files/');
    MicImageStore.fetch = (url) async {
      fetched.add(url);
      final f = File('${tmp.path}/${url.hashCode}.png');
      await f.writeAsBytes(base64Decode(_png));
      return f;
    };
  });

  Future<void> enter(WidgetTester tester, {Map<String, Object?>? micImages, String mode = '1'}) async {
    final raw = <String, dynamic>{'id': 1, if (micImages != null) 'mic_images': micImages};
    RoomData.instance.room = EnterRoomModel(id: 1, ownerId: 7, mode: mode, raw: raw);
    await tester.runAsync(() => MicImageStore.syncRoom(micImages));
  }

  Future<void> pump(WidgetTester tester, Widget seat) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(home: Scaffold(body: Center(child: seat))),
      ));
    });
    await tester.pump();
  }

  String? drawnFile(WidgetTester tester) {
    for (final img in tester.widgetList<Image>(find.byType(Image))) {
      final p = img.image;
      if (p is FileImage) return p.file.path;
    }
    return null;
  }

  Future<void> general(WidgetTester tester) => tester.runAsync(() => MicImageStore.sync(
      (open: 'mic/g-open.png', close: 'mic/g-close.png'), {'1': const RoomModeMeta(id: '1')}));

  testWidgets('a room that wears a seat: its empty and locked seats draw that seat, not the general one', (tester) async {
    await general(tester);
    await enter(tester, micImages: {'open': 'mic/room-open.png', 'close': 'mic/room-close.png'});
    await pump(tester, const EmptySeat(index: 1, size: 80));
    expect(drawnFile(tester), isNotNull);
    expect(drawnFile(tester), MicImageStore.roomPathFor(MicSide.open));
    expect(drawnFile(tester), isNot(MicImageStore.pathFor(MicSide.open)));

    await pump(tester, const LockedSeatWidget(index: 1, size: 80));
    expect(drawnFile(tester), MicImageStore.roomPathFor(MicSide.close));
    expect(drawnFile(tester), isNot(MicImageStore.pathFor(MicSide.close)));
  });

  testWidgets('a room with no seat of its own draws the general pictures, as before', (tester) async {
    await general(tester);
    await enter(tester);
    await pump(tester, const EmptySeat(index: 1, size: 80));
    expect(drawnFile(tester), MicImageStore.pathFor(MicSide.open));
    expect(drawnFile(tester), isNotNull);
    expect(MicImageStore.roomPathFor(MicSide.open), isNull);
  });

  testWidgets('a room with no seat and no general picture draws the bundle', (tester) async {
    await enter(tester);
    await pump(tester, const EmptySeat(index: 1, size: 80));
    expect(drawnFile(tester), isNull);
    expect(find.byType(Image), findsWidgets);
  });

  testWidgets('empty sides and a host that is not ours are not downloaded: the seat falls back', (tester) async {
    await general(tester);
    fetched.clear();
    await enter(tester, micImages: {'open': '', 'close': 'https://evil.example/x.png'});
    expect(fetched, isEmpty);
    await pump(tester, const EmptySeat(index: 1, size: 80));
    expect(drawnFile(tester), MicImageStore.pathFor(MicSide.open));
  });

  testWidgets('the enter-room answer itself brings the seat: parsing it downloads the pictures of the room', (tester) async {
    await tester.runAsync(() async {
      EnterRoomModel.fromJson({
        'id': 41,
        'owner_id': 7,
        'mode': '1',
        'mic_images': {'open': 'mic/parsed-open.png', 'close': 'mic/parsed-close.png'},
      });
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    expect(fetched.length, 2);
    expect(MicImageStore.roomPathFor(MicSide.open, micImages: {'open': 'mic/parsed-open.png'}), isNotNull);
  });

  testWidgets('the download lands after the seat is drawn: the seat changes its picture without a new pump of the page', (tester) async {
    await general(tester);
    // the gate lives in the real zone (the test body runs in fake async), so it is opened from there
    late Completer<void> gate;
    await tester.runAsync(() async => gate = Completer<void>());
    MicImageStore.fetch = (url) async {
      await gate.future;
      final f = File('${tmp.path}/${url.hashCode}.png');
      await f.writeAsBytes(base64Decode(_png));
      return f;
    };
    RoomData.instance.room = EnterRoomModel(id: 1, ownerId: 7, mode: '1', raw: {'id': 1, 'mic_images': {'open': 'mic/late-open.png', 'close': 'mic/late-close.png'}});
    await pump(tester, const EmptySeat(index: 1, size: 80));
    expect(drawnFile(tester), MicImageStore.pathFor(MicSide.open), reason: 'before the download: the general picture');

    await tester.runAsync(() async {
      final pending = MicImageStore.syncRoom({'open': 'mic/late-open.png', 'close': 'mic/late-close.png'});
      gate.complete();
      await pending;
    });
    await tester.pump();
    expect(drawnFile(tester), MicImageStore.roomPathFor(MicSide.open));
    expect(drawnFile(tester), isNot(MicImageStore.pathFor(MicSide.open)));
  });

  testWidgets('the owner changes the seat while the room is open: the update answer downloads the new pictures and the seat follows', (tester) async {
    await general(tester);
    await tester.runAsync(() async {
      RoomData.instance.room = EnterRoomModel.fromJson({'id': 51, 'owner_id': 7, 'mode': '1', 'mic_images': {'open': 'mic/a-open.png', 'close': 'mic/a-close.png'}});
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await pump(tester, const EmptySeat(index: 1, size: 80));
    final first = drawnFile(tester);
    expect(first, MicImageStore.roomPathFor(MicSide.open));

    await tester.runAsync(() async {
      RoomData.instance.room = EnterRoomModel.fromJson({'id': 51, 'mic_images': {'open': 'mic/b-open.png', 'close': 'mic/b-close.png'}});
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    expect(fetched.where((u) => u.contains('b-open') || u.contains('b-close')).length, 2);
    expect(drawnFile(tester), isNot(first), reason: 'the seat the owner changed to');
    expect(drawnFile(tester), MicImageStore.roomPathFor(MicSide.open));
  });

  testWidgets('a download that throws leaves the seat on the general picture and throws nothing at the page', (tester) async {
    await general(tester);
    MicImageStore.fetch = (url) async => throw StateError('network');
    await tester.runAsync(() async {
      EnterRoomModel.fromJson({'id': 61, 'owner_id': 7, 'mode': '1', 'mic_images': {'open': 'mic/x-open.png', 'close': 'mic/x-close.png'}});
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await pump(tester, const EmptySeat(index: 1, size: 80));
    expect(tester.takeException(), isNull);
    expect(drawnFile(tester), MicImageStore.pathFor(MicSide.open));
  });

  testWidgets('the seat of one room does not leak into the next room', (tester) async {
    await general(tester);
    await enter(tester, micImages: {'open': 'mic/room-open.png', 'close': 'mic/room-close.png'});
    await enter(tester);
    await pump(tester, const EmptySeat(index: 1, size: 80));
    expect(drawnFile(tester), MicImageStore.pathFor(MicSide.open));
  });
}
