import 'package:general/src/features/room/room_keys.dart';
import 'package:general/src/features/room/room_mode_meta.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/mic_image_store.dart';

/// SEAT PICTURES: the global pair and each room mode's.
///
/// The server sends '' when the owner went back to the default; the phone
/// that had downloaded the custom picture must forget it at once, not keep
/// drawing it until a reinstall. A mode with its own picture draws that one,
/// a mode without falls back to the global one, then to the bundle.
void main() {
  late Directory tmp;
  late List<String> fetched;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_mic_image_store_test');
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
    fetched = [];
    MicImageStore.fetch = (url) async {
      fetched.add(url);
      final file = File('${tmp.path}/${url.hashCode}.png');
      await file.writeAsBytes([1, 2, 3]);
      return file;
    };
  });

  Map<String, RoomModeMeta> modes(Map<String, ({String open, String close})> m) =>
      {
        for (final e in m.entries)
          e.key: RoomModeMeta(
              id: e.key, micOpen: e.value.open, micClose: e.value.close),
      };

  test('an empty config after a stored picture clears the key and the file',
      () async {
    await MicImageStore.sync((open: 'mic/open.png', close: 'mic/close.png'), {});
    final openPath = MicImageStore.pathFor(MicSide.open)!;
    expect(File(openPath).existsSync(), isTrue);
    expect(MicImageStore.pathFor(MicSide.close), isNotNull);

    await MicImageStore.sync((open: '', close: ''), {});

    expect(MicImageStore.pathFor(MicSide.open), isNull);
    expect(MicImageStore.pathFor(MicSide.close), isNull);
    expect(File(openPath).existsSync(), isFalse, reason: 'the file is gone');
    final box = Hive.box(KeysManager.USER_BOX);
    expect(box.get(RoomKeys.micImageOpen), isNull);
    expect(box.get(RoomKeys.micImageOpenUrl), isNull);
    expect(box.get(RoomKeys.micImageClose), isNull);
  });

  test('open and close are never swapped: each side draws its own picture',
      () async {
    await MicImageStore.sync((open: 'mic/open.png', close: 'mic/close.png'), {
      '6': const RoomModeMeta(
          id: '6', micOpen: 'mic/six-open.png', micClose: 'mic/six-close.png'),
    });
    String file(String rel) =>
        '${tmp.path}/${EndPoints.getImage(rel).hashCode}.png'
            .replaceAll(r'\', '/');
    String norm(String? p) => (p ?? '').replaceAll(r'\', '/');
    expect(norm(MicImageStore.pathFor(MicSide.open)), file('mic/open.png'));
    expect(norm(MicImageStore.pathFor(MicSide.close)), file('mic/close.png'));
    expect(norm(MicImageStore.pathFor(MicSide.open, mode: '6')),
        file('mic/six-open.png'));
    expect(norm(MicImageStore.pathFor(MicSide.close, mode: '6')),
        file('mic/six-close.png'));
  });

  test('clearing one side leaves the other side alone', () async {
    await MicImageStore.sync((open: 'mic/open.png', close: 'mic/close.png'), {});
    await MicImageStore.sync((open: '', close: 'mic/close.png'), {});
    expect(MicImageStore.pathFor(MicSide.open), isNull);
    expect(MicImageStore.pathFor(MicSide.close), isNotNull);
  });

  test('an unchanged picture is not downloaded again, a changed one is',
      () async {
    await MicImageStore.sync((open: 'mic/open.png', close: null), {});
    await MicImageStore.sync((open: 'mic/open.png', close: null), {});
    expect(fetched, hasLength(1));
    await MicImageStore.sync((open: 'mic/open2.png', close: null), {});
    expect(fetched, hasLength(2), reason: 'a new URL invalidates the cache');
  });

  test('a server that sends no mic_images leaves the stored pair alone',
      () async {
    await MicImageStore.sync((open: 'mic/open.png', close: null), {});
    await MicImageStore.sync(null, {});
    expect(MicImageStore.pathFor(MicSide.open), isNotNull);
  });

  test('a link on any other host is never downloaded and clears the slot',
      () async {
    await MicImageStore.sync((open: 'mic/open.png', close: null), {});
    fetched.clear();
    await MicImageStore.sync(
        (open: 'https://evil.example.org/open.png', close: null), {});
    expect(fetched, isEmpty);
    expect(MicImageStore.pathFor(MicSide.open), isNull);
  });

  test('a mode with its own picture draws it; the others draw the global one',
      () async {
    await MicImageStore.sync((
      open: 'mic/global-open.png',
      close: 'mic/global-close.png'
    ), modes({
      '6': (open: 'mic/six-open.png', close: 'mic/six-close.png'),
      '1': (open: '', close: ''),
    }));

    final six = MicImageStore.pathFor(MicSide.open, mode: '6');
    final one = MicImageStore.pathFor(MicSide.open, mode: '1');
    final global = MicImageStore.pathFor(MicSide.open);
    expect(six, isNotNull);
    expect(six, isNot(global), reason: 'mode 6 has its own');
    expect(one, global, reason: 'mode 1 has none: the global one');
    expect(MicImageStore.pathFor(MicSide.open, mode: '9'), global,
        reason: 'a mode the config does not list: the global one');
  });

  test('no mode picture and no global one: the bundled picture', () async {
    await MicImageStore.sync((open: '', close: ''), modes({
      '6': (open: '', close: ''),
    }));
    expect(MicImageStore.pathFor(MicSide.open, mode: '6'), isNull);
    expect(MicImageStore.pathFor(MicSide.close, mode: '6'), isNull);
  });

  test('a mode that goes back to the default drops its own picture', () async {
    await MicImageStore.sync((open: '', close: ''), modes({
      '6': (open: 'mic/six-open.png', close: ''),
    }));
    final path = MicImageStore.pathFor(MicSide.open, mode: '6')!;
    await MicImageStore.sync((open: '', close: ''), modes({
      '6': (open: '', close: ''),
    }));
    expect(MicImageStore.pathFor(MicSide.open, mode: '6'), isNull);
    expect(File(path).existsSync(), isFalse);
  });

  test('a picture two slots share survives one of them being cleared',
      () async {
    await MicImageStore.sync((open: 'mic/same.png', close: ''), modes({
      '6': (open: 'mic/same.png', close: ''),
    }));
    final shared = MicImageStore.pathFor(MicSide.open)!;
    await MicImageStore.sync((open: 'mic/same.png', close: ''), modes({
      '6': (open: '', close: ''),
    }));
    expect(File(shared).existsSync(), isTrue,
        reason: 'the global slot still draws it');
    expect(MicImageStore.pathFor(MicSide.open), shared);
  });

  test('a download that fails keeps what the phone already shows', () async {
    await MicImageStore.sync((open: 'mic/open.png', close: ''), {});
    final before = MicImageStore.pathFor(MicSide.open);
    MicImageStore.fetch = (_) async => null;
    await MicImageStore.sync((open: 'mic/open-new.png', close: ''), {});
    expect(MicImageStore.pathFor(MicSide.open), before);
  });

  group('RoomModeMeta mic_images', () {
    test('parses both sides and survives the Hive round trip', () {
      final parsed = RoomModeMeta.mapFromJson([
        {
          'id': 6,
          'mic_images': {'open': ' a.png ', 'close': 'b.png'},
        },
        {'id': 1},
      ]);
      expect(parsed['6']!.micOpen, 'a.png');
      expect(parsed['6']!.micClose, 'b.png');
      expect(parsed['1']!.micOpen, '');
      final back =
          RoomModeMeta.decodeMap(RoomModeMeta.encodeMap(parsed));
      expect(back['6'], parsed['6']);
      expect(jsonDecode(RoomModeMeta.encodeMap(parsed)), isA<List>());
    });

    test('a malformed mic_images is the bundled picture, not a crash', () {
      final parsed = RoomModeMeta.mapFromJson([
        {'id': 3, 'mic_images': 'oops'},
        {'id': 4, 'mic_images': {'open': null}},
      ]);
      expect(parsed['3']!.micOpen, '');
      expect(parsed['4']!.micOpen, '');
    });
  });
}
