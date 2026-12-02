// The Star modes' seat (Star 20, 30, 40: one family): the mode draws its own seats whole, in its own fixed colours, and nothing of it leaves its cell. The room's
// other modes keep the seats the room's look gives them.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/utils/cache/keys_manager.dart';
import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/room/presentation/component/seat_config/empty_seat_widget.dart';
import 'package:general/src/features/room/presentation/component/seat_config/locked_seat_widget.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_avatar_widget.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_metrics.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_role_mark.dart';
import 'package:general/src/features/room/presentation/component/seat_config/star_seat_grid.dart';
import 'package:general/src/features/room/presentation/component/seat_config/star_seat_look.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room_mode_star20/room_mode_star20_entry.dart';
import 'package:general/src/features/room_mode_star30/room_mode_star30_entry.dart';
import 'package:general/src/features/room_mode_star40/room_mode_star40_entry.dart';
import 'package:general/src/components/person_look/avatar_overlay_metrics.dart';
import 'package:general/src/core/base/internal_slot.dart';
import 'package:general/src/features/room_mode_star20/room_mode_star20_module.dart';
import 'package:general/src/features/room_mode_star30/room_mode_star30_module.dart';
import 'package:general/src/features/room_mode_star40/room_mode_star40_module.dart';
import 'package:get_it/get_it.dart';
import 'package:hive_flutter/hive_flutter.dart';

class _Controller implements UTDRoomController {
  @override
  final ValueNotifier<Set<String>> activeSpeakers = ValueNotifier({});

  @override
  final ValueNotifier<Set<String>> mutedParticipants = ValueNotifier({});

  @override
  final ValueNotifier<UTDRoomMode> currentMode = ValueNotifier(UTDRoomMode.defaultMode);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _controller = _Controller();

UTDRoomMode _star20() => roomModeStar20Entry.builder(const RoomSeatModeKit());

Widget _app(Widget child, {TextDirection dir = TextDirection.ltr, Size size = const Size(360, 780), bool reduceMotion = false, double topPadding = 0}) => MediaQuery(
      data: MediaQueryData(size: size, disableAnimations: reduceMotion, padding: EdgeInsets.only(top: topPadding)),
      child: ScreenUtilInit(
        designSize: const Size(360, 640),
        builder: (_, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'AppFont'),
          builder: (context, c) => Directionality(textDirection: dir, child: c!),
          home: Scaffold(backgroundColor: const Color(0xFFF1EDE4), body: Align(alignment: Alignment.topLeft, child: child)),
        ),
      ),
    );

Widget _cell(Widget seat) => SizedBox(width: 72, height: 90, child: seat);

void main() {
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_star_seat_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    roomSeatLooks[roomModeStar20Id] = const StarSeatLook(StarSeatGeometry.star20);
    _controller.activeSpeakers.value = {};
    _controller.mutedParticipants.value = {};
    _controller.currentMode.value = _star20();
    RoomData.instance.utdController = _controller;
    RoomData.instance.room = EnterRoomModel(id: 5, ownerId: 7);
    RoomData.instance.adminsInRoom
      ..clear()
      ..['8'] = 'admin';
  });
  tearDown(() {
    RoomData.instance.adminsInRoom.clear();
    RoomData.instance.utdController = null;
  });

  group('the mode', () {
    test('is mode 10 with 20 seats in 4 rows of 5, the host first, named 20 Seats', () {
      final mode = _star20();
      expect(mode.id, '10');
      expect(mode.seatCount, 20);
      expect(mode.rows.map((r) => r.length), [5, 5, 5, 5]);
      expect(mode.rows.expand((r) => r).toList(), List.generate(20, (i) => i));
      expect(mode.displayName, '20 Seats');
    });
  });

  group('the empty and the locked seat', () {
    testWidgets('the first empty seat is the host chair and says Host; the others say No.N', (tester) async {
      await tester.pumpWidget(_app(Column(children: [_cell(const EmptySeat(index: 0, size: 72)), _cell(const EmptySeat(index: 6, size: 72))])));
      expect(find.byKey(const ValueKey('starSeatHostFace')), findsOneWidget);
      expect(find.byKey(const ValueKey('starSeatHostLabel')), findsOneWidget);
      expect(find.text('No.7'), findsOneWidget);
      expect(find.byKey(const ValueKey('starSeatEmptyFace')), findsOneWidget);
    });

    testWidgets('the number stays Latin No.N in an Arabic room', (tester) async {
      await tester.pumpWidget(_app(_cell(const EmptySeat(index: 1, size: 72)), dir: TextDirection.rtl));
      expect(find.text('No.2'), findsOneWidget);
    });

    testWidgets('a locked seat shows the lock and its number', (tester) async {
      await tester.pumpWidget(_app(_cell(const LockedSeatWidget(index: 6, size: 72))));
      expect(find.byKey(const ValueKey('starSeatLockedFace')), findsOneWidget);
      expect(find.text('No.7'), findsOneWidget);
    });

    testWidgets('the face is 43 dp in its 72 x 90 cell and the line under it starts 6 dp below', (tester) async {
      await tester.pumpWidget(_app(_cell(const EmptySeat(index: 1, size: 72))));
      final cell = tester.getRect(find.byKey(const ValueKey('starSeatCell')));
      final face = tester.getRect(find.byKey(const ValueKey('starSeatEmptyFace')));
      expect(cell.size, const Size(72, 90));
      expect(face.size, const Size(43, 43));
      expect(face.center.dx, cell.center.dx);
      expect(face.top, cell.top);
      final label = tester.getRect(find.text('No.2'));
      expect(label.center.dy, closeTo(cell.top + 43 + 6 + 8, 1.5));
    });
  });

  group('the Star modes have no seat pictures of their own (owner 11-27)', () {
    testWidgets("the empty, the host and the locked seat draw the seat every room draws (the room's, else the settings', else the default), as a round face", (tester) async {
      await tester.pumpWidget(_app(Column(children: [_cell(const EmptySeat(index: 0, size: 72)), _cell(const EmptySeat(index: 3, size: 72)), _cell(const LockedSeatWidget(index: 6, size: 72))])));
      for (final key in ['starSeatHostFace', 'starSeatEmptyFace', 'starSeatLockedFace']) {
        expect(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Image)), findsOneWidget, reason: key);
        expect(tester.widget(find.byKey(ValueKey(key))), isA<ClipRRect>(), reason: key);
      }
    });

    test('the four star_seat_* pictures are not in the app and nothing names them', () {
      for (final name in ['empty', 'host', 'locked', 'ring']) {
        expect(File('lib/src/features/room/assets/icons/star_seat_$name.png').existsSync(), isFalse, reason: name);
      }
      for (final f in ['lib/src/features/room/assets.yaml', 'lib/src/features/room/room_assets.dart', 'lib/src/features/room/presentation/component/seat_config/star_seat_look.dart']) {
        expect(File(f).readAsStringSync(), isNot(contains('star_seat_')), reason: f);
      }
    });
  });

  group('the occupied seat', () {
    Widget seat(String id, {String name = 'Sara', String? frame}) => _cell(SeatAvatarWidget(
          userId: id,
          size: 72,
          attributes: {'name': name, 'avatar': '', if (frame != null) 'fr': frame, if (frame != null) 'frt': 'png'},
        ));

    testWidgets('a person in a seat: the face (no gold ring: the Star modes have no pictures of their own), the name, an open green mic', (tester) async {
      await tester.pumpWidget(_app(seat('9')));
      expect(find.byKey(const ValueKey('starSeatRing')), findsNothing);
      expect(find.text('Sara'), findsOneWidget);
      expect(find.byKey(const ValueKey('starMicOpen')), findsOneWidget);
      expect(find.byKey(const ValueKey('starMicMuted')), findsNothing);
    });

    testWidgets('a muted person has the orange crossed mic', (tester) async {
      _controller.mutedParticipants.value = {'9'};
      await tester.pumpWidget(_app(seat('9')));
      expect(find.byKey(const ValueKey('starMicMuted')), findsOneWidget);
      expect(find.byIcon(Icons.mic_off_rounded), findsOneWidget);
    });

    testWidgets('the owner and an admin have their mark beside the name, a guest has none', (tester) async {
      await tester.pumpWidget(_app(Column(children: [seat('7'), seat('8'), seat('9')])));
      expect(find.byKey(const ValueKey('seatRoleOwner')), findsOneWidget);
      expect(find.byKey(const ValueKey('seatRoleAdmin')), findsOneWidget);
      expect(find.byType(SeatRoleMark), findsNWidgets(2));
    });

    testWidgets('the mark, the long name, the mic and the face all stay inside the cell', (tester) async {
      await tester.pumpWidget(_app(seat('7', name: 'A very long name of a person in the room')));
      final cell = tester.getRect(find.byKey(const ValueKey('starSeatCell')));
      for (final key in const ['seatRoleOwner', 'starSeatName', 'starMicOpen', 'starSeatFace']) {
        final r = tester.getRect(find.byKey(ValueKey(key)));
        expect(cell.contains(r.topLeft) && cell.contains(r.bottomRight - const Offset(0.01, 0.01)), isTrue, reason: '$key $r is outside $cell');
      }
    });

    testWidgets('the store frame is drawn over the face, bigger than it (130 / 75), and cut at the sides of its column', (tester) async {
      await tester.pumpWidget(_app(seat('9', frame: 'https://example.invalid/frame.png')));
      final frame = tester.getRect(find.byKey(const ValueKey('starSeatFrame')));
      final face = tester.getRect(find.byKey(const ValueKey('starSeatFace')));
      expect(frame.width, closeTo(face.width * 130 / 75, 0.01));
      expect(frame.center.dx, closeTo(face.center.dx, 0.01));
      expect(frame.center.dy, closeTo(face.center.dy, 0.01));
      expect(find.ancestor(of: find.byKey(const ValueKey('starSeatFrame')), matching: find.byType(ClipRect)), findsWidgets);
    });

    testWidgets('someone speaking has two rings, none when muted, one still ring when motion is reduced', (tester) async {
      _controller.activeSpeakers.value = {'9'};
      await tester.pumpWidget(_app(seat('9')));
      expect(find.byKey(const ValueKey('starSpeakingRing')), findsOneWidget);
      expect(find.byKey(const ValueKey('starSpeakingRing2')), findsOneWidget);

      _controller.mutedParticipants.value = {'9'};
      await tester.pump();
      expect(find.byKey(const ValueKey('starSpeakingRing')), findsNothing);

      _controller.mutedParticipants.value = {};
      await tester.pump();
      await tester.pumpWidget(_app(seat('9'), reduceMotion: true));
      expect(find.byKey(const ValueKey('starSpeakingRing')), findsOneWidget);
      expect(find.byKey(const ValueKey('starSpeakingRing2')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the layers', () {
    int at(WidgetTester tester, Finder f) => tester.allWidgets.toList().indexOf(f.evaluate().first.widget);

    testWidgets('in a seat: photo, frame, mic, then the name and the capsule above all of them', (tester) async {
      await tester.pumpWidget(_app(_cell(const SeatAvatarWidget(userId: '9', size: 72, attributes: {'name': 'Sara', 'avatar': '', 'fr': 'https://example.invalid/f.png', 'frt': 'png'}))));
      final ring = at(tester, find.byKey(const ValueKey('starSeatFace')));
      final frame = at(tester, find.byKey(const ValueKey('starSeatFrame')));
      final mic = at(tester, find.byKey(const ValueKey('starMicOpen')));
      final name = at(tester, find.byKey(const ValueKey('starSeatName')));
      final capsule = at(tester, find.byKey(const ValueKey('starSeatCapsule')));
      expect([ring, frame, mic, name, capsule]..sort(), [ring, frame, mic, name, capsule]);
    });

    testWidgets('the frame is the photo times the app-wide ratio, 130 / 75', (tester) async {
      await tester.pumpWidget(_app(_cell(const SeatAvatarWidget(userId: '9', size: 72, attributes: {'name': 'Sara', 'avatar': '', 'fr': 'https://example.invalid/f.png', 'frt': 'png'}))));
      final frame = tester.getRect(find.byKey(const ValueKey('starSeatFrame')));
      expect(frame.width, closeTo(30 * 130 / 75, 0.01));
    });

    testWidgets('the row below is painted first: its frame rising into this row is under this row names', (tester) async {
      Widget seatOf(int i) => i == 5
          ? const SeatAvatarWidget(userId: '9', size: 72, attributes: {'name': 'Lower', 'avatar': '', 'fr': 'https://example.invalid/f.png', 'frt': 'png'})
          : i == 0
              ? const SeatAvatarWidget(userId: '8', size: 72, attributes: {'name': 'Upper', 'avatar': ''})
              : const SizedBox();
      await tester.pumpWidget(_app(SizedBox(width: 360, child: StarSeatGrid(rows: roomModeStar20Rows, geometry: StarSeatGeometry.star20, seatBuilder: seatOf))));
      final lowerFrame = at(tester, find.byKey(const ValueKey('starSeatFrame')));
      final upperName = at(tester, find.text('Upper'));
      final upperCapsule = tester.allWidgets.toList().indexOf(find.byKey(const ValueKey('starSeatCapsule')).evaluate().last.widget);
      expect(lowerFrame, lessThan(upperName), reason: 'the frame of the seat below is painted before the name above');
      expect(lowerFrame, lessThan(upperCapsule));
      // and it really reaches up into that row: its top is above the lower row top
      final frame = tester.getRect(find.byKey(const ValueKey('starSeatFrame')));
      expect(frame.top, lessThan(12 + 90));
    });

    testWidgets('a frame is cut at the sides of its column and does not cover the seat beside it', (tester) async {
      await tester.pumpWidget(_app(_cell(const SeatAvatarWidget(userId: '9', size: 72, attributes: {'name': 'Sara', 'avatar': '', 'fr': 'https://example.invalid/f.png', 'frt': 'png'}))));
      expect(find.byType(ClipRect), findsWidgets);
      final clip = tester.widget<ClipRect>(find.descendant(of: find.byKey(const ValueKey('starSeatCell')), matching: find.byType(ClipRect)).first);
      final rect = clip.clipper!.getClip(const Size(72, 90));
      expect(rect.left, 0);
      expect(rect.right, 72);
    });
  });

  group('a dense mode of the family', () {
    const dense = StarSeatGeometry(cellWidth: 45, cellHeight: 81, face: 34, faceToLine: 4, faceWithFrame: 30);
    Widget cell(Map<String, String> attributes) => SizedBox(width: 45, height: 81, child: SeatAvatarWidget(userId: '9', size: 45, attributes: attributes));

    testWidgets('the photo is 34 dp alone and 30 dp with a frame, whose box is 52 dp: the family limit, not the 24.8 dp the seat metrics give', (tester) async {
      roomSeatLooks[roomModeStar20Id] = const StarSeatLook(dense);
      await tester.pumpWidget(_app(cell(const {'name': 'Sara', 'avatar': ''})));
      expect(tester.getRect(find.byKey(const ValueKey('starSeatFace'))).width, 34);
      await tester.pumpWidget(_app(cell(const {'name': 'Sara', 'avatar': '', 'fr': 'https://example.invalid/f.png', 'frt': 'png'})));
      expect(tester.getRect(find.byKey(const ValueKey('starSeatFace'))).width, 30);
      expect(tester.getRect(find.byKey(const ValueKey('starSeatFrame'))).width, closeTo(52.0, 0.1));
    });

    testWidgets('the owner and the admin mark stay beside the name, not on the photo, in the 45 dp column too; the name takes the rest and is cut with dots', (tester) async {
      roomSeatLooks[roomModeStar20Id] = const StarSeatLook(dense);
      for (final (id, key) in const [('7', 'seatRoleOwner'), ('8', 'seatRoleAdmin')]) {
        await tester.pumpWidget(_app(SizedBox(
          width: 45,
          height: 81,
          child: SeatAvatarWidget(userId: id, size: 45, attributes: const {'name': 'Abdelrahman', 'avatar': ''}),
        )));
        final cell = tester.getRect(find.byKey(const ValueKey('starSeatCell')));
        final mark = tester.getRect(find.byKey(ValueKey(key)));
        final name = tester.getRect(find.byKey(const ValueKey('starSeatName')));
        final photo = tester.getRect(find.byKey(const ValueKey('starSeatFace')));
        expect(mark.right, lessThanOrEqualTo(name.left + 0.01), reason: '$key stands before the name');
        expect((mark.center.dy - name.center.dy).abs(), lessThan(3), reason: '$key is in the name line');
        expect(mark.top, greaterThanOrEqualTo(photo.bottom), reason: '$key is under the photo, not on it');
        expect(cell.contains(mark.topLeft) && cell.contains(mark.bottomRight - const Offset(0.01, 0.01)), isTrue);
        expect(cell.contains(name.topLeft) && cell.contains(name.bottomRight - const Offset(0.01, 0.01)), isTrue);
        expect(tester.widget<Text>(find.byKey(const ValueKey('starSeatName'))).overflow, TextOverflow.ellipsis);
        expect(name.width, lessThan(45 - 14 - 3 + 0.01));
      }
    });

    test('the other modes keep the seat metrics limit on the frame (a 45 cell and a 45 seat: a 24.8 dp photo)', () {
      final m = SeatMetrics.forSeat(45, cell: 45);
      expect(m.avatar, closeTo(24.8, 0.1));
    });
  });

  group('Star 30 and Star 40', () {
    UTDRoomMode mode(String n) => (n == '30' ? roomModeStar30Entry : roomModeStar40Entry).builder(const RoomSeatModeKit());

    test('are modes 11 and 12: 30 seats in 5 rows of 6, 40 seats in 5 rows of 8, the host first, named 30 Seats and 40 Seats', () {
      final a = mode('30');
      expect([a.id, a.seatCount, a.displayName], ['11', 30, '30 Seats']);
      expect(a.rows.map((r) => r.length), [6, 6, 6, 6, 6]);
      expect(a.rows.expand((r) => r).toList(), List.generate(30, (i) => i));
      final b = mode('40');
      expect([b.id, b.seatCount, b.displayName], ['12', 40, '40 Seats']);
      expect(b.rows.map((r) => r.length), [8, 8, 8, 8, 8]);
      expect(b.rows.expand((r) => r).toList(), List.generate(40, (i) => i));
    });

    test('the measures of the spec: cells 60 x 82 and 45 x 81, faces 40 and 34 (26 and 30 with a frame), the dense capsule only in 40', () {
      const a = StarSeatGeometry.star30;
      const b = StarSeatGeometry.star40;
      expect([a.cellWidth, a.cellHeight, a.face, a.faceWithFrame, a.compactCapsule], [60, 82, 40, 26, false]);
      expect([b.cellWidth, b.cellHeight, b.face, b.faceWithFrame, b.compactCapsule], [45, 81, 34, 30, true]);
      expect(AvatarOverlayMetrics.overlayFor(b.faceWithFrame), closeTo(52, 0.1));
    });

    testWidgets('the grids on 360: 6 columns of 60 and 82 dp rows (410), 8 columns of 45 and 81 dp rows (405)', (tester) async {
      Widget grid(List<List<int>> rows, StarSeatGeometry g) => SizedBox(
            width: 360,
            child: StarSeatGrid(rows: rows, geometry: g, seatBuilder: (i) => Container(key: ValueKey('seat$i'), color: const Color(0x22000000))),
          );
      await tester.pumpWidget(_app(grid(mode('30').rows, StarSeatGeometry.star30), size: const Size(360, 900)));
      expect(tester.getRect(find.byKey(const ValueKey('seat0'))), const Rect.fromLTWH(0, 12, 60, 82));
      expect(tester.getRect(find.byKey(const ValueKey('seat29'))).bottomRight, const Offset(360, 12 + 5 * 82));
      await tester.pumpWidget(_app(grid(mode('40').rows, StarSeatGeometry.star40), size: const Size(360, 900)));
      expect(tester.getRect(find.byKey(const ValueKey('seat0'))), const Rect.fromLTWH(0, 12, 45, 81));
      expect(tester.getRect(find.byKey(const ValueKey('seat39'))).bottomRight, const Offset(360, 12 + 5 * 81));
    });

    testWidgets('on a 640 high screen both scroll in their own space; on 780 neither does (the chat keeps 266 and 286)', (tester) async {
      Widget grid(UTDRoomMode m, StarSeatGeometry g) => SizedBox(width: 360, child: StarSeatGrid(rows: m.rows, geometry: g, seatBuilder: (i) => SizedBox(key: ValueKey('seat$i'))));
      for (final (m, g) in [(mode('30'), StarSeatGeometry.star30), (mode('40'), StarSeatGeometry.star40)]) {
        await tester.pumpWidget(_app(grid(m, g), size: const Size(360, 640)));
        expect(find.byKey(const ValueKey('starSeatGridScroll')), findsOneWidget);
        await tester.pumpWidget(_app(grid(m, g), size: const Size(360, 780)));
        expect(find.byKey(const ValueKey('starSeatGridScroll')), findsNothing);
      }
    });

    testWidgets('in Star 40 the owner and admin mark stand beside the name in the 45 dp column, never on the photo; the name is cut with dots', (tester) async {
      roomSeatLooks[roomModeStar40Id] = const StarSeatLook(StarSeatGeometry.star40);
      _controller.currentMode.value = mode('40');
      for (final (id, key) in const [('7', 'seatRoleOwner'), ('8', 'seatRoleAdmin')]) {
        await tester.pumpWidget(_app(SizedBox(width: 45, height: 81, child: SeatAvatarWidget(userId: id, size: 45, attributes: const {'name': 'Abdelrahman', 'avatar': ''}))));
        final cell = tester.getRect(find.byKey(const ValueKey('starSeatCell')));
        final mark = tester.getRect(find.byKey(ValueKey(key)));
        final name = tester.getRect(find.byKey(const ValueKey('starSeatName')));
        final photo = tester.getRect(find.byKey(const ValueKey('starSeatFace')));
        expect(cell.size, const Size(45, 81));
        expect(photo.width, 34);
        expect(mark.right, lessThanOrEqualTo(name.left + 0.01), reason: '$key stands before the name');
        expect((mark.center.dy - name.center.dy).abs(), lessThan(3));
        expect(mark.top, greaterThanOrEqualTo(photo.bottom), reason: '$key is under the photo, not on it');
        expect(cell.contains(mark.topLeft) && cell.contains(mark.bottomRight - const Offset(0.01, 0.01)), isTrue);
        expect(cell.contains(name.topLeft) && cell.contains(name.bottomRight - const Offset(0.01, 0.01)), isTrue);
        expect(tester.widget<Text>(find.byKey(const ValueKey('starSeatName'))).overflow, TextOverflow.ellipsis);
      }
    });

    testWidgets('Star 40 asks the charisma capsule for its dense form, Star 20 and 30 do not', (tester) async {
      final asked = <RoomSeatContext>[];
      roomSeatBadgeSlot.register(InternalSlot<Widget Function(BuildContext, RoomSeatContext)>(
        id: 'probe',
        order: 1,
        feature: 'charizma',
        builder: (context, seat) {
          asked.add(seat);
          return const SizedBox();
        },
      ));
      addTearDown(roomSeatBadgeSlot.clear);
      for (final (m, g) in [(_star20(), StarSeatGeometry.star20), (mode('30'), StarSeatGeometry.star30), (mode('40'), StarSeatGeometry.star40)]) {
        asked.clear();
        roomSeatLooks[m.id] = StarSeatLook(g);
        _controller.currentMode.value = m;
        await tester.pumpWidget(_app(SizedBox(width: g.cellWidth, height: g.cellHeight, child: EmptySeat(key: ValueKey('probe${m.id}'), index: 3, size: 60))));
        expect(asked, isNotEmpty);
        expect(asked.last.compact, m.id == '12', reason: 'mode ${m.id}');
        expect(asked.last.party && asked.last.stacked, isTrue);
        expect(asked.last.diamond, isTrue, reason: 'the Star counter is the diamond one in mode ${m.id}');
      }
    });
  });

  group('the geometry of the three modes', () {
    final all = <String, (StarSeatGeometry, List<List<int>>, double, double, double, bool)>{
      // name: geometry, rows, cell width, cell height, face with a frame, dense capsule
      'Star 20': (StarSeatGeometry.star20, roomModeStar20Rows, 72, 90, 30, false),
      'Star 30': (StarSeatGeometry.star30, roomModeStar30Rows, 60, 82, 26, false),
      'Star 40': (StarSeatGeometry.star40, roomModeStar40Rows, 45, 81, 30, true),
    };

    for (final e in all.entries) {
      final (g, rows, w, h, framed, dense) = e.value;
      test('${e.key}: a cell of $w x $h, the columns fill a 360 screen, the content fits the row', () {
        expect([g.cellWidth, g.cellHeight, g.faceWithFrame, g.compactCapsule], [w, h, framed, dense]);
        expect(rows.first.length * g.cellWidth, 360, reason: 'no margin at the sides');
        expect(g.face + g.faceToLine + g.lineHeight + g.lineToCapsule + g.capsuleHeight, lessThanOrEqualTo(g.cellHeight));
        expect(g.faceWithFrame, lessThanOrEqualTo(g.face));
        expect(g.lineHeight, 16);
        expect(g.capsuleHeight, 16);
      });

      test('${e.key}: the frame of a seat with one stays 2 dp or more clear of the seat beside it', () {
        final frame = AvatarOverlayMetrics.overlayFor(g.faceWithFrame);
        // the frame reaches (frame - cell) / 2 into each neighbour column; the neighbour's photo starts (cell - face) / 2 inside it
        final clear = (g.cellWidth - g.face) / 2 - (frame - g.cellWidth) / 2;
        expect(clear, greaterThanOrEqualTo(e.key == 'Star 40' ? 2 : 0), reason: '${e.key} clear $clear');
      });
    }

    test('the heights of the grids: 360, 410 and 405 dp', () {
      expect(roomModeStar20Rows.length * StarSeatGeometry.star20.cellHeight, 360);
      expect(roomModeStar30Rows.length * StarSeatGeometry.star30.cellHeight, 410);
      expect(roomModeStar40Rows.length * StarSeatGeometry.star40.cellHeight, 405);
    });
  });

  group('the review of 11-24', () {
    Widget seat(String id, {String? frame}) => _cell(SeatAvatarWidget(
          userId: id,
          size: 72,
          attributes: {'name': 'Sara', 'avatar': '', if (frame != null) 'fr': frame, if (frame != null) 'frt': 'png'},
        ));

    testWidgets('the mic badge is at the bottom of the photo on the END side: right in English, left in Arabic', (tester) async {
      for (final (dir, sign) in [(TextDirection.ltr, 1), (TextDirection.rtl, -1)]) {
        await tester.pumpWidget(_app(seat('9'), dir: dir));
        final mic = tester.getRect(find.byKey(const ValueKey('starMicOpen')));
        final face = tester.getRect(find.byKey(const ValueKey('starSeatFace')));
        expect((mic.center.dx - face.center.dx).sign, sign.toDouble(), reason: '$dir');
        expect(mic.center.dy, greaterThan(face.center.dy), reason: 'under the photo\'s middle');
        expect(mic.center.dx - face.center.dx, closeTo(sign * 43 / 2 * 0.707, 0.5));
      }
    });

    testWidgets('there is no gold ring any more (owner 11-27): without a frame the face is bare, with a frame the frame is drawn around it', (tester) async {
      await tester.pumpWidget(_app(seat('9')));
      expect(find.byKey(const ValueKey('starSeatRing')), findsNothing);
      expect(find.byKey(const ValueKey('starSeatFrame')), findsNothing);
      await tester.pumpWidget(_app(seat('9', frame: 'https://example.invalid/f.png')));
      expect(find.byKey(const ValueKey('starSeatRing')), findsNothing);
      expect(find.byKey(const ValueKey('starSeatFrame')), findsOneWidget);
      expect(tester.getRect(find.byKey(const ValueKey('starSeatFace'))).width, 30, reason: 'the photo fills the face (the smaller one while a frame hangs on it)');
    });

    testWidgets('the mic is green while open and orange while muted', (tester) async {
      Color fill(WidgetTester t, String key) => ((t.widget<Container>(find.byKey(ValueKey(key))).decoration) as BoxDecoration).color!;
      await tester.pumpWidget(_app(seat('9')));
      expect(fill(tester, 'starMicOpen'), StarSeatColors.micOpen);
      expect(StarSeatColors.micOpen.toARGB32() & 0xFFFFFF, 0x35C96B);
      _controller.mutedParticipants.value = {'9'};
      await tester.pump();
      expect(fill(tester, 'starMicMuted'), StarSeatColors.micMuted);
      expect(StarSeatColors.micMuted.toARGB32() & 0xFFFFFF, 0xF2921A);
    });

    testWidgets('a speaking person with a frame gives the frame a soft gold glow; muted or silent, none', (tester) async {
      await tester.pumpWidget(_app(seat('9', frame: 'https://example.invalid/f.png')));
      expect(find.byKey(const ValueKey('starSeatFrameGlow')), findsNothing);
      _controller.activeSpeakers.value = {'9'};
      await tester.pump();
      expect(find.byKey(const ValueKey('starSeatFrameGlow')), findsOneWidget);
      expect(find.byKey(const ValueKey('starSpeakingRing')), findsOneWidget, reason: 'the rings come out from under the frame');
      _controller.mutedParticipants.value = {'9'};
      await tester.pump();
      expect(find.byKey(const ValueKey('starSeatFrameGlow')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a role that changes after the seat was built changes the mark (roleVersion)', (tester) async {
      await tester.pumpWidget(_app(seat('9')));
      expect(find.byType(SeatRoleMark), findsNothing);
      RoomData.instance.adminsInRoom['9'] = 'admin';
      RoomData.instance.bumpRoleVersion();
      await tester.pump();
      expect(find.byKey(const ValueKey('seatRoleAdmin')), findsOneWidget);
      RoomData.instance.adminsInRoom.remove('9');
      RoomData.instance.bumpRoleVersion();
      await tester.pump();
      expect(find.byType(SeatRoleMark), findsNothing);
    });

    test('the three modules register their layout and their look', () {
      roomSeatLooks.clear();
      for (final (module, id) in [
        (RoomModeStar20Module(), roomModeStar20Id),
        (RoomModeStar30Module(), roomModeStar30Id),
        (RoomModeStar40Module(), roomModeStar40Id),
      ]) {
        module.registerDependencies(GetIt.asNewInstance());
        expect(roomSeatLooks[id], isA<StarSeatLook>(), reason: 'mode $id');
        expect(roomSeatModeSlot.visible().any((e) => e.id == id), isTrue, reason: 'mode $id');
      }
      expect((roomSeatLooks[roomModeStar40Id]! as StarSeatLook).geometry, StarSeatGeometry.star40);
    });
  });

  group('the other modes', () {
    testWidgets('keep the seats of the room look: no Star part is drawn', (tester) async {
      _controller.currentMode.value = UTDRoomMode.defaultMode;
      await tester.pumpWidget(_app(Column(children: [
        _cell(const EmptySeat(index: 1, size: 72)),
        _cell(const LockedSeatWidget(index: 1, size: 72)),
        _cell(const SeatAvatarWidget(userId: '9', size: 72, attributes: {'name': 'Sara', 'avatar': ''})),
      ])));
      expect(find.byKey(const ValueKey('starSeatCell')), findsNothing);
      expect(find.byKey(const ValueKey('starSeatRing')), findsNothing);
      expect(find.text('No.2'), findsNothing);
    });
  });

  group('the grid', () {
    Widget grid() => SizedBox(width: 360, child: StarSeatGrid(
          rows: roomModeStar20Rows,
          geometry: StarSeatGeometry.star20,
          seatBuilder: (i) => Container(key: ValueKey('seat$i'), color: const Color(0x22000000)),
        ));

    testWidgets('5 columns of a fifth of the screen, 90 dp rows, no side margin, 12 dp under the bar', (tester) async {
      await tester.pumpWidget(_app(grid()));
      final first = tester.getRect(find.byKey(const ValueKey('seat0')));
      final last = tester.getRect(find.byKey(const ValueKey('seat19')));
      expect(first, const Rect.fromLTWH(0, 12, 72, 90));
      expect(last.right, 360);
      expect(last.bottom, 12 + 4 * 90);
      expect(tester.getRect(find.byKey(const ValueKey('seat5'))).top, 12 + 90);
      expect(find.byKey(const ValueKey('starSeatGridScroll')), findsNothing);
    });

    testWidgets('in Arabic the host is at the right edge', (tester) async {
      await tester.pumpWidget(_app(grid(), dir: TextDirection.rtl));
      expect(tester.getRect(find.byKey(const ValueKey('seat0'))).right, 360);
    });

    testWidgets('a short screen scrolls the grid inside its own space and keeps 240 dp for the chat', (tester) async {
      await tester.pumpWidget(_app(grid(), size: const Size(360, 640), topPadding: 28));
      final scroll = tester.getRect(find.byKey(const ValueKey('starSeatGridScroll')));
      expect(scroll.height, closeTo(640 - 28 - 67 - 12 - 240, 0.01), reason: 'the status bar is read, not a fixed 95');
      expect(scroll.height, lessThan(4 * 90));
    });
  });
}
