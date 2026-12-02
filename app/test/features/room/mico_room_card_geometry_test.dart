import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/ui/app_tokens.dart';
import 'package:general/src/features/profile/personal_data/country_places.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/domain/entities/room_parts_entity.dart';
import 'package:general/src/features/room/home_looks/mico/mico_room_card.dart';
import 'package:general/src/features/room/room_card_looks.dart';
import 'package:hive/hive.dart';

// The mico card against its original in the tego tree (its mico room card): the cover fills the tile, rounded 20; the viewers chip 8 from the
// top and the start; the lock badges 34 from the top and 8 from the end; the live pill 8 from the start and 8 from the bottom; the name 8 from the end
// (never over the badges on its start side), one line, 12 sp heavy; the scrim 62 high. Geometry only: the inks are panel roles, not the tego palette.
const _room = RoomEntity(
  id: 1,
  roomId: 'r-1',
  name: 'A very long room name that cannot fit on one line of the tile',
  visitorsCount: 42,
  passwordStatus: true,
  streamType: 'audio',
  ownerName: 'Mona',
  ownerImage: '',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() async {
    registerUserCountryPlaces();
    // The app's own font, as the real card has it: the test font (every glyph a square as wide as the size) would make any name fill the line.
    final font = FontLoader('AppFont')
      ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Bold.ttf'));
    await font.load();
    tmp = await Directory.systemTemp.createTemp('appgo_mico_card');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  const tile = Size(180, 200);

  Future<Rect> pump(WidgetTester tester, TextDirection dir, {RoomEntity room = _room}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) return;
      prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Directionality(
          textDirection: dir,
          child: Scaffold(body: Align(alignment: Alignment.topLeft, child: SizedBox(width: tile.width, height: tile.height, child: MicoRoomCard(roomEntity: room)))),
        ),
      ),
    ));
    await tester.pump();
    return tester.getRect(find.byType(MicoRoomCard));
  }

  testWidgets('ltr: the chips and the pill sit on the corners of the tile at the tego offsets', (tester) async {
    final t = await pump(tester, TextDirection.ltr);
    final viewers = tester.getRect(find.byKey(const ValueKey('mico_viewers')));
    expect(viewers.left - t.left, closeTo(8, 0.5));
    expect(viewers.top - t.top, closeTo(8, 0.5));
    final lock = tester.getRect(find.byKey(const ValueKey('mico_lock')));
    expect(lock.top - t.top, closeTo(34, 0.5));
    expect(t.right - lock.right, closeTo(8, 0.5));
    final pill = tester.getRect(find.byKey(const ValueKey('mico_bottom_start')));
    expect(pill.left - t.left, closeTo(8, 0.5));
    expect(t.bottom - pill.bottom, closeTo(8, 0.5));
  });

  testWidgets('the name is one line, 8 from the end, 12 sp heavy', (tester) async {
    final t = await pump(tester, TextDirection.ltr);
    final name = tester.getRect(find.byKey(const ValueKey('mico_name')));
    expect(t.right - name.right, closeTo(8, 0.5));
    final text = tester.widget<Text>(find.byKey(const ValueKey('mico_name')));
    expect(text.maxLines, 1);
    expect(text.style!.fontSize, 12);
    expect(text.style!.fontWeight, FontWeight.w700);
    expect(text.textAlign, TextAlign.end);
  });

  // Falcon-style room: type badge + agency badge + owner avatar make the badges ~112 wide (audit 11-19: the agency badge and the avatar sat on the name).
  const wornRoom = RoomEntity(
    id: 2,
    roomId: 'r-2',
    name: 'Room 2',
    visitorsCount: 14,
    streamType: 'live',
    agency: AgencyEntity(id: 3, name: 'Falcon'),
    ownerName: 'Host 2',
    ownerImage: '',
  );

  for (final dir in TextDirection.values) {
    testWidgets('$dir: the name never touches the badges and stays inside the tile, with the agency badge and the avatar on (the name stacks above them)', (tester) async {
      final t = await pump(tester, dir, room: wornRoom);
      final badges = tester.getRect(find.byKey(const ValueKey('mico_bottom_start')));
      final name = tester.getRect(find.byKey(const ValueKey('mico_name')));
      expect(badges.width, greaterThan(80), reason: 'the room wears all three badges');
      expect(badges.overlaps(name), isFalse, reason: 'badges $badges name $name');
      expect(name.left >= t.left && name.right <= t.right, isTrue, reason: 'name $name tile $t');
      expect(name.bottom, lessThanOrEqualTo(badges.top + 0.5), reason: 'with an agency the name is on the line above the badges');
      expect(name.width, greaterThan(40), reason: 'the name keeps room to be read');
      expect(t.bottom - badges.bottom, closeTo(8, 0.5));
      // the badges stay at the start edge, 8 in, in both reading directions
      if (dir == TextDirection.ltr) {
        expect(badges.left - t.left, closeTo(8, 0.5));
      } else {
        expect(t.right - badges.right, closeTo(8, 0.5));
      }
    });
  }

  // Agency badge and no avatar: the badges are narrower than the tile, so a row that slid to the wrong edge would show.
  const agencyOnly = RoomEntity(id: 4, roomId: 'r-4', name: 'Room 4', visitorsCount: 3, streamType: 'live', agency: AgencyEntity(id: 3, name: 'Falcon'));
  for (final dir in TextDirection.values) {
    testWidgets('$dir: stacked, narrow badges still sit at the start edge, 8 in', (tester) async {
      final t = await pump(tester, dir, room: agencyOnly);
      final badges = tester.getRect(find.byKey(const ValueKey('mico_bottom_start')));
      expect(badges.width, lessThan(t.width - 16 - 10), reason: 'narrow enough to move: $badges');
      if (dir == TextDirection.ltr) {
        expect(badges.left - t.left, closeTo(8, 0.5));
      } else {
        expect(t.right - badges.right, closeTo(8, 0.5));
      }
    });
  }

  for (final dir in TextDirection.values) {
    testWidgets('$dir: a room with no agency keeps the name and the badges on one row', (tester) async {
      await pump(tester, dir);
      final badges = tester.getRect(find.byKey(const ValueKey('mico_bottom_start')));
      final name = tester.getRect(find.byKey(const ValueKey('mico_name')));
      expect(name.bottom, greaterThan(badges.top), reason: 'name $name badges $badges: the name is not on a line of its own');
      expect(name.top, lessThan(badges.bottom));
      expect(badges.overlaps(name), isFalse);
    });
  }

  // A long agency name ("Falcon Agency") was cut at 36 dp and read "Falc..." although the stacked line has room for more: the badge now takes what the
  // line leaves after the type badge and the avatar (up to 72 dp of text) and still ends inside the tile.
  const longAgency = RoomEntity(id: 5, roomId: 'r-5', name: 'Room 5', visitorsCount: 3, streamType: 'live', agency: AgencyEntity(id: 3, name: 'Falcon Agency'));
  for (final dir in TextDirection.values) {
    testWidgets('$dir: a long agency name gets more than 36 dp and the badges stay inside the tile', (tester) async {
      final t = await pump(tester, dir, room: longAgency);
      final text = tester.getRect(find.text('Falcon Agency'));
      expect(text.width, greaterThan(36 * 1.0), reason: 'the agency name was cut at 36 dp: $text');
      final badges = tester.getRect(find.byKey(const ValueKey('mico_bottom_start')));
      expect(badges.left >= t.left + 8 - 0.5 && badges.right <= t.right - 8 + 0.5, isTrue, reason: 'badges $badges tile $t');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('rtl mirrors it: the chip on the right, the name on the left', (tester) async {
    final t = await pump(tester, TextDirection.rtl);
    final viewers = tester.getRect(find.byKey(const ValueKey('mico_viewers')));
    expect(t.right - viewers.right, closeTo(8, 0.5));
    final name = tester.getRect(find.byKey(const ValueKey('mico_name')));
    expect(name.left - t.left, closeTo(8, 0.5));
    final lock = tester.getRect(find.byKey(const ValueKey('mico_lock')));
    expect(lock.left - t.left, closeTo(8, 0.5));
  });

  testWidgets('the scrim is 62 high at the bottom, the card is clipped round at 20, and the cover fills the tile', (tester) async {
    final t = await pump(tester, TextDirection.ltr);
    final scrim = tester.getRect(find.byKey(const ValueKey('mico_scrim')));
    expect(scrim.height, closeTo(62, 0.5));
    expect(scrim.bottom, closeTo(t.bottom, 0.5));
    expect(scrim.left, closeTo(t.left, 0.5));
    expect(scrim.right, closeTo(t.right, 0.5));
    final clip = tester.widget<ClipRRect>(find.descendant(of: find.byType(MicoRoomCard), matching: find.byType(ClipRRect)).first);
    expect(clip.borderRadius, BorderRadius.circular(20));
    expect(t.size, tile);
  });

  testWidgets('the inks are panel roles: the name is the ink over a cover, the viewers chip the cover scrim with its edge', (tester) async {
    await pump(tester, TextDirection.ltr);
    final text = tester.widget<Text>(find.byKey(const ValueKey('mico_name')));
    expect(text.style!.color, AppRole.onCover);
    final chip = tester.widget<Container>(find.descendant(of: find.byKey(const ValueKey('mico_viewers')), matching: find.byType(Container)).first);
    final deco = chip.decoration! as BoxDecoration;
    expect(deco.color, AppRole.coverScrim);
    expect((deco.border! as Border).top.color, AppRole.coverScrimBorder);
  });

  test('no mico file but the palette holds a colour of its own: roles only (owner decision 11-12; the palette is the 11-23 exception)', () {
    const banned = ['Color(0x', 'ColorManager.white', 'ColorManager.black', 'ColorManager.onDark', 'Colors.', 'MicoColors'];
    final files = Directory('lib/src/features/room/home_looks/mico').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')).toList();
    expect(files.length, greaterThanOrEqualTo(2), reason: 'the scan sees the mico files');
    for (final f in files) {
      // the one file of the mico folder that names colours: the theme's own fixed palette (owner decision 2026-11-23, written at its top)
      if (f.path.replaceAll(r'\', '/').endsWith('mico/mico_palette.dart')) continue;
      final src = f.readAsStringSync();
      for (final b in banned) {
        expect(src.contains(b), isFalse, reason: '${f.path} holds $b');
      }
    }
  });

  test('the look is registered under the id the server declares', () {
    expect(roomsCardMico, 'mico');
    lookRegistry.clear();
    registerRoomCardLooks();
    expect(lookRegistry.all.where((e) => e.point == 'voice_rooms.card').map((e) => e.look).toSet(), {'flat', 'glass', 'mico', 'snapy'});
    lookRegistry.clear();
  });
}
