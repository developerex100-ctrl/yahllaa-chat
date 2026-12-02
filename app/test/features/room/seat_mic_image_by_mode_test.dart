import 'package:general/src/features/room/room_mode_meta.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/mic_image_store.dart';
import 'package:general/src/features/room/presentation/component/seat_config/empty_seat_widget.dart';
import 'package:general/src/features/room/presentation/component/seat_config/locked_seat_widget.dart';
import 'package:general/src/features/room/room.dart';

/// An empty seat draws the open picture and a locked seat the close
/// picture of THE ROOM'S MODE -- the mode's own, else the global one, else the
/// bundled asset.
const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

void main() {
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_seat_mic_mode_test');
    Hive.init('${tmp.path}/hive');
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() async {
    await Hive.box(KeysManager.USER_BOX).clear();
    EndPoints.setStorageBaseUrl('https://cdn.example/files/');
    MicImageStore.fetch = (url) async {
      final f = File('${tmp.path}/${url.hashCode}.png');
      await f.writeAsBytes(base64Decode(_png));
      return f;
    };
  });

  Future<void> sync(WidgetTester tester, String globalOpen, String globalClose,
      Map<String, RoomModeMeta> modes) async {
    await tester.runAsync(() => MicImageStore.sync(
        (open: globalOpen, close: globalClose), modes));
  }

  Future<void> pump(WidgetTester tester, Widget seat, String mode) async {
    RoomData.instance.room = EnterRoomModel(id: 1, ownerId: 7, mode: mode);
    await tester.runAsync(() async {
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(home: Scaffold(body: Center(child: seat))),
      ));
    });
    await tester.pump();
  }

  /// The local file path the seat draws, or null when it draws the bundle.
  String? drawnFile(WidgetTester tester) {
    for (final img in tester.widgetList<Image>(find.byType(Image))) {
      final p = img.image;
      if (p is FileImage) return p.file.path;
    }
    return null;
  }

  const modeSix = RoomModeMeta(
      id: '6', micOpen: 'mic/six-open.png', micClose: 'mic/six-close.png');
  const modeOne = RoomModeMeta(id: '1');

  testWidgets('a mode with its own picture: the empty seat draws it',
      (tester) async {
    await sync(tester, 'mic/g-open.png', 'mic/g-close.png',
        {'6': modeSix, '1': modeOne});
    await pump(tester, const EmptySeat(index: 1, size: 80), '6');
    expect(drawnFile(tester), MicImageStore.pathFor(MicSide.open, mode: '6'));
    expect(drawnFile(tester), isNot(MicImageStore.pathFor(MicSide.open)));
  });

  testWidgets('a mode without one: the empty seat draws the global picture',
      (tester) async {
    await sync(tester, 'mic/g-open.png', 'mic/g-close.png',
        {'6': modeSix, '1': modeOne});
    await pump(tester, const EmptySeat(index: 1, size: 80), '1');
    expect(drawnFile(tester), MicImageStore.pathFor(MicSide.open));
    expect(drawnFile(tester), isNotNull);
  });

  testWidgets('neither: the empty seat draws the bundled asset',
      (tester) async {
    await sync(tester, '', '', {'6': const RoomModeMeta(id: '6')});
    await pump(tester, const EmptySeat(index: 1, size: 80), '6');
    expect(drawnFile(tester), isNull);
    expect(find.byType(Image), findsWidgets);
  });

  testWidgets('the locked seat follows the mode with the close picture',
      (tester) async {
    await sync(tester, 'mic/g-open.png', 'mic/g-close.png',
        {'6': modeSix, '1': modeOne});
    await pump(tester, const LockedSeatWidget(index: 1, size: 80), '6');
    expect(drawnFile(tester), MicImageStore.pathFor(MicSide.close, mode: '6'));
    await pump(tester, const LockedSeatWidget(index: 1, size: 80), '1');
    expect(drawnFile(tester), MicImageStore.pathFor(MicSide.close));
  });

  testWidgets('going back to the default makes the seat draw the bundle again',
      (tester) async {
    await sync(tester, '', '', {'6': modeSix});
    await pump(tester, const EmptySeat(index: 1, size: 80), '6');
    expect(drawnFile(tester), isNotNull);
    await sync(tester, '', '', {'6': const RoomModeMeta(id: '6')});
    await pump(tester, const EmptySeat(index: 2, size: 80), '6');
    expect(drawnFile(tester), isNull);
  });
}
