// Owner order 11-29: the seat's name was stuck to the frame (a worn frame hangs under the face, and the name sat on its ribbon). In every seat mode the name
// now hangs clear of the frame's lower edge, and the charisma capsule clear of the name. The seat reads no theme (the four looks of the room share it), so one
// run covers every theme; the names and badges are checked on the real seat widgets of every mode, with a long name, a big frame and the charisma capsule.
//
// SEAT_SPACING_DIR=<dir> also writes a PNG of each mode (the frame's box drawn as a ring, the review aid the owner asked for).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/person_look/avatar_overlay_metrics.dart';
import 'package:general/src/core/base/internal_slot.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/core/utils/cache/keys_manager.dart';
import 'package:general/src/features/charizma/charizma_config.dart';
import 'package:general/src/features/charizma/data/model/charisma_level_model.dart';
import 'package:general/src/features/charizma/data/model/charisma_model.dart';
import 'package:general/src/features/charizma/domain/use_case/get_charisma_extra_data_uc.dart';
import 'package:general/src/features/charizma/domain/use_case/get_charisma_levels_uc.dart';
import 'package:general/src/features/charizma/domain/use_case/reset_charisma_uc.dart';
import 'package:general/src/features/charizma/domain/use_case/start_charisma_uc.dart';
import 'package:general/src/features/charizma/presentation/bloc/charisma_bloc.dart';
import 'package:general/src/features/charizma/presentation/charisma_badge_widget.dart';
import 'package:general/src/features/charizma/presentation/charisma_places.dart';
import 'package:general/src/features/charizma/presentation/charisma_visibility.dart';
import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_avatar_widget.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_metrics.dart';
import 'package:general/src/features/room/room.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'room_seat_modes_registration.dart';

const _name = 'Abdelrahman Mohamed The Very Long Name';
// an svga frame: it draws nothing in a test, so the seat under it stays visible; the box it is laid out in is the real one
const _frame = 'https://t/big_winged_frame.svga';

class _Controller implements UTDRoomController {
  @override
  final ValueNotifier<Set<String>> activeSpeakers = ValueNotifier({});

  @override
  final ValueNotifier<Set<String>> mutedParticipants = ValueNotifier({});

  @override
  final ValueNotifier<UTDRoomMode> currentMode = ValueNotifier(UTDRoomMode.defaultMode);

  @override
  final UTDSeatController seatController = _SeatController();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SeatController implements UTDSeatController {
  @override
  final ValueNotifier<List<SeatState>> seats = ValueNotifier(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _controller = _Controller();

class _Start implements StartCharismaUC {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Reset implements ResetCharismaUC {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Extra implements GetCharismaExtraDataUC {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Levels implements GetCharismaLevelsUC {
  @override
  Future<List<CharismaLevelModel>> call() async => const [CharismaLevelModel(id: 1, level: 1, points: 0, image: 'https://t/l.png')];
}

/// The real charisma capsule with a real count (1.2M) for every seat.
Future<void> _setUpCharisma(Iterable<String> ids) async {
  if (di.isRegistered<CharismaBloc>()) await di.unregister<CharismaBloc>();
  final bloc = CharismaBloc(startCharismaUC: _Start(), resetCharismaUC: _Reset(), getCharismaExtraDataUC: _Extra(), getCharismaLevelsUC: _Levels());
  di.registerSingleton<CharismaBloc>(bloc);
  bloc.add(UpdateCharismaEvent(data: [for (final id in ids) CharismaModel(userId: int.parse(id), total: '1.2M', position: 0, totalValue: 1200000)]));
  charismaBadgeEnabled.value = false;
  CharismaVisibility.visible.value = true;
}

/// Every render object under [root] in the order it is painted (a Stack paints its children first to last).
List<RenderObject> _paintOrder(RenderObject root) {
  final out = <RenderObject>[];
  void walk(RenderObject o) {
    out.add(o);
    o.visitChildren(walk);
  }

  walk(root);
  return out;
}

bool _isName(Widget w) => (w is Text && w.data == _name) || (w is TextScroll && w.text == _name);

class _Rings extends CustomPainter {
  _Rings(this.rects);

  final List<Rect> rects;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFFFFC107);
    for (final r in rects) {
      canvas.drawOval(r, p);
    }
  }

  @override
  bool shouldRepaint(_Rings old) => true;
}

Widget _host(Widget child, GlobalKey shot, List<Rect> rings, double width, {double height = 900}) => RepaintBoundary(
      key: shot,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            MediaQuery(
              data: MediaQueryData(size: Size(width, height)),
              child: ScreenUtilInit(
                designSize: const Size(400, 900),
                builder: (_, __) => MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: ThemeData(fontFamily: 'AppFont'),
                  home: Scaffold(backgroundColor: const Color(0xFF2A1740), body: Align(alignment: Alignment.topCenter, child: child)),
                ),
              ),
            ),
            Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Rings(rings)))),
          ],
        ),
      ),
    );

void main() {
  late Directory tmp;
  final dir = Platform.environment['SEAT_SPACING_DIR'];

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('seat_frame_name_spacing_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
    roomSeatBadgeSlot.register(charismaSeatBadge);
    registerRoomSeatModes();
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });
  tearDown(() async {
    RoomData.instance.utdController = null;
    charismaBadgeEnabled.value = false;
    CharismaVisibility.visible.value = false;
    if (di.isRegistered<CharismaBloc>()) await di.unregister<CharismaBloc>();
  });

  registerRoomSeatModes();
  final modes = RoomScreenState.buildRoomModes();

  test('every seat mode of the room is covered, the cinema apart (it draws no names)', () {
    expect(modes.map((m) => m.id).toSet(), {'1', '2', '3', '5', '6', '7', '8', '9', '10', '11', '12'});
  });

  for (final mode in modes.where((m) => m.id != '5')) {
    testWidgets('mode ${mode.id} (${mode.seatCount} seats): the name is clear of the frame, the charisma clear of the name', (tester) async {
      const width = 393.0;
      await tester.binding.setSurfaceSize(const Size(width, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.runAsync(() async {
        final font = FontLoader('AppFont')..addFont(rootBundle.load('assets/fonts/app/NotoSans-Medium.ttf'));
        await font.load();
      });
      final seatSize = mode.computeSeatSize(width);
      final ids = [for (var i = 0; i < mode.seatCount; i++) '${100 + i}'];
      final seats = [
        for (var i = 0; i < mode.seatCount; i++)
          SeatState(index: i, occupantUserId: ids[i], attributes: {'name': _name, 'avatar': '', 'fr': _frame, 'frt': 'svga'}),
      ];
      await _setUpCharisma(ids);
      _controller.currentMode.value = mode;
      _controller.seatController.seats.value = seats;
      RoomData.instance.utdController = _controller;

      Widget seatAt(int i) => UTDSeatWidget(
            seat: seats[i],
            size: seatSize,
            avatarBuilder: (userId, size, attributes, _, __, ___) => SeatAvatarWidget(userId: userId, attributes: attributes, size: size),
          );
      final layout = mode.containerBuilder != null
          ? mode.containerBuilder!(seats, seatAt)
          : UTDSeatGrid(
              rows: mode.rows,
              seatSize: seatSize,
              seats: seats,
              rowSpacing: SeatMetrics.gridRowSpacing,
              avatarBuilder: (userId, size, attributes, _, __, ___) => SeatAvatarWidget(userId: userId, attributes: attributes, size: size),
            );

      final shot = GlobalKey();
      await tester.pumpWidget(_host(layout, shot, const [], width));
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);

      final rings = <Rect>[];
      final labels = <int, Rect>{};
      final faces = <int, Rect>{};
      for (var k = 0; k < ids.length; k++) {
        final id = ids[k];
        final seat = find.byWidgetPredicate((w) => w is SeatAvatarWidget && w.userId == id);
        final frame = find.descendant(of: seat, matching: find.byKey(ValueKey('frame_$id')));
        final name = find.descendant(of: seat, matching: find.byWidgetPredicate(_isName));
        final badge = find.descendant(of: seat, matching: find.byType(CharismaBadge));
        expect(frame, findsOneWidget, reason: 'seat $id wears the frame');
        expect(name, findsWidgets, reason: 'seat $id shows the name');
        expect(badge, findsWidgets, reason: 'seat $id shows the charisma capsule');
        if (!const {'10', '11', '12'}.contains(mode.id)) expect(find.descendant(of: seat, matching: find.textContaining('1.2M')), findsWidgets, reason: 'seat $id: the count is drawn');
        final f = tester.getRect(frame);
        final n = tester.getRect(name.first);
        rings.add(f);
        faces[k] = Rect.fromCenter(center: f.center, width: f.width / AvatarOverlayMetrics.ratio, height: f.width / AvatarOverlayMetrics.ratio);
        labels[k] = n;
        if (const {'10', '11', '12'}.contains(mode.id)) {
          // the seat of a Star mode is drawn in its cell: what hangs under it (the last row too) stays inside it
          final cell = tester.getRect(find.descendant(of: seat, matching: find.byKey(const ValueKey('starSeatCell'))));
          expect(n.bottom, lessThanOrEqualTo(cell.bottom + 0.5), reason: 'mode ${mode.id} seat $id: name $n outside the cell $cell');
        }
        expect(n.top, greaterThanOrEqualTo(f.bottom + SeatMetrics.frameNameGap - 0.5), reason: 'seat $id: name $n clear of the frame $f');
        if (badge.evaluate().isNotEmpty) {
          final b = tester.getRect(badge.first);
          if (const {'10', '11', '12'}.contains(mode.id)) {
            final cell = tester.getRect(find.descendant(of: seat, matching: find.byKey(const ValueKey('starSeatCell'))));
            expect(b.bottom, lessThanOrEqualTo(cell.bottom + 0.5), reason: 'mode ${mode.id} seat $id: capsule $b outside the cell $cell');
          }
          // the look that stacks the capsule under the name (every look but the base one, which keeps it on the face's edge)
          if (b.top >= n.top) {
            expect(b.top, greaterThanOrEqualTo(n.bottom + SeatMetrics.nameBadgeGap - 0.5), reason: 'seat $id: capsule $b clear of the name $n');
            labels[k] = n.expandToInclude(b);
          }
        }
      }

      // the name and the capsule of a seat are painted over the frame of every seat they touch (the rows below paint after the row above in a plain Column)
      final order = _paintOrder(tester.binding.renderViews.first);
      final frameObjects = <int, RenderObject>{};
      final labelObjects = <int, RenderObject>{};
      for (var k = 0; k < ids.length; k++) {
        final seat = find.byWidgetPredicate((w) => w is SeatAvatarWidget && w.userId == ids[k]);
        frameObjects[k] = tester.renderObject(find.descendant(of: seat, matching: find.byKey(ValueKey('frame_${ids[k]}'))));
        labelObjects[k] = tester.renderObject(find.descendant(of: seat, matching: find.byWidgetPredicate(_isName)).first);
      }
      for (var i = 0; i < ids.length; i++) {
        for (var j = 0; j < ids.length; j++) {
          if (i == j || !labels[i]!.overlaps(rings[j])) continue;
          expect(order.indexOf(labelObjects[i]!), greaterThan(order.indexOf(frameObjects[j]!)), reason: 'mode ${mode.id}: the labels of seat $i are under the frame of seat $j');
        }
      }

      // what hangs under a seat (the name and the capsule) never lands on the face of a seat of the row below
      for (var r = 0; r + 1 < mode.rows.length; r++) {
        for (final i in mode.rows[r]) {
          for (final j in mode.rows[r + 1]) {
            expect(labels[i]!.overlaps(faces[j]!), isFalse, reason: 'mode ${mode.id}: labels of seat $i ${labels[i]} on the face of seat $j ${faces[j]}');
            // Star 20 and 30 shrink the face under a frame (Star 40 is too dense for it: its labels are painted over the frame below instead) so that the frame of the row below stays clear of what hangs under this one
            if (const {'10', '11'}.contains(mode.id)) {
              expect(labels[i]!.overlaps(rings[j]), isFalse, reason: 'mode ${mode.id}: labels of seat $i ${labels[i]} touch the frame of seat $j ${rings[j]}');
            }
          }
        }
      }

      if (dir != null) {
        await tester.pumpWidget(_host(layout, shot, rings, width));
        await tester.pump();
        await tester.runAsync(() async {
          final boundary = shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
          Directory(dir).createSync(recursive: true);
          File('$dir/mode_${mode.id}_${mode.seatCount}.png').writeAsBytesSync(bytes.buffer.asUint8List());
        });
      }
    });
  }
  // a screen too short to leave the chat and the bar their room: the rows scroll in their own space instead of overflowing (the Star grid's rule)
  for (final id in const ['3', '2', '1', '7']) {
    testWidgets('mode $id on a 360 x 640 screen: no overflow, the rows scroll when they do not fit', (tester) async {
      final mode = modes.firstWhere((m) => m.id == id);
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final seatSize = mode.computeSeatSize(360);
      final ids = [for (var i = 0; i < mode.seatCount; i++) '${100 + i}'];
      final seats = [
        for (var i = 0; i < mode.seatCount; i++) SeatState(index: i, occupantUserId: ids[i], attributes: {'name': _name, 'avatar': '', 'fr': _frame, 'frt': 'svga'}),
      ];
      await _setUpCharisma(ids);
      _controller.currentMode.value = mode;
      _controller.seatController.seats.value = seats;
      RoomData.instance.utdController = _controller;
      Widget seatAt(int i) => UTDSeatWidget(
            seat: seats[i],
            size: seatSize,
            avatarBuilder: (userId, size, attributes, _, __, ___) => SeatAvatarWidget(userId: userId, attributes: attributes, size: size),
          );
      // the room's column: the top bar and its gap above, the chat and the bar (at least 240) under the seats
      final room = Column(
        children: [
          const SizedBox(height: SeatRows.topBarHeight + SeatRows.gridTopGap),
          mode.containerBuilder!(seats, seatAt),
          const SizedBox(height: SeatRows.chatReserve),
        ],
      );
      await tester.pumpWidget(_host(room, GlobalKey(), const [], 360, height: 640));
      await tester.pump();
      await tester.pump();
      // a RenderFlex overflow is reported as an exception
      expect(tester.takeException(), isNull, reason: 'mode $id overflows a 360 x 640 screen');
      final grid = find.byKey(const ValueKey('seatRows'));
      expect(grid, findsOneWidget);
      final scrolled = find.byKey(const ValueKey('seatRowsScroll')).evaluate().isNotEmpty;
      final fullHeight = tester.getSize(grid).height;
      if (!scrolled) expect(SeatRows.topBarHeight + SeatRows.gridTopGap + fullHeight + SeatRows.chatReserve, lessThanOrEqualTo(640));
    });
  }

  testWidgets('on a tall screen the rows of mode 1 do not scroll', (tester) async {
    final mode = modes.firstWhere((m) => m.id == '1');
    await tester.binding.setSurfaceSize(const Size(360, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    _controller.currentMode.value = mode;
    RoomData.instance.utdController = _controller;
    final seats = [for (var i = 0; i < mode.seatCount; i++) SeatState(index: i, occupantUserId: null, attributes: const {})];
    _controller.seatController.seats.value = seats;
    await tester.pumpWidget(_host(mode.containerBuilder!(seats, (i) => SizedBox(width: 60, height: 60, key: ValueKey('s$i'))), GlobalKey(), const [], 360, height: 1000));
    await tester.pump();
    expect(find.byKey(const ValueKey('seatRowsScroll')), findsNothing);
  });
}
