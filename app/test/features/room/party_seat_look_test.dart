// The party room's seat (owner decision 11-24, to match the Stream demo): the owner's house and an admin's blue person stand beside the name in the same line, the empty chair
// of the owner is its own and says «Host», the other empty seats say their number in the name's type, the charisma is a capsule under the name, and the mute stays on the
// photo. The mico seat is not touched by any of it, and neither are the modes that draw their own seats.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/core/utils/cache/keys_manager.dart';
import 'package:general/src/features/room/room_assets.dart';
import 'package:general/src/core/widgets/initials_avatar.dart';
import 'package:general/src/features/charizma/charizma_config.dart';
import 'package:general/src/features/charizma/data/model/charisma_level_model.dart';
import 'package:general/src/features/charizma/data/model/charisma_model.dart';
import 'package:general/src/features/charizma/domain/use_case/get_charisma_extra_data_uc.dart';
import 'package:general/src/features/charizma/domain/use_case/get_charisma_levels_uc.dart';
import 'package:general/src/features/charizma/domain/use_case/reset_charisma_uc.dart';
import 'package:general/src/features/charizma/domain/use_case/start_charisma_uc.dart';
import 'package:general/src/features/charizma/presentation/bloc/charisma_bloc.dart';
import 'package:general/src/features/charizma/presentation/charisma_places.dart';
import 'package:general/src/features/charizma/presentation/charisma_visibility.dart';
import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/room/app_room_spec.dart';
import 'package:general/src/features/room/presentation/component/seat_config/empty_seat_widget.dart';
import 'package:general/src/features/room/presentation/component/seat_config/locked_seat_widget.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_avatar_widget.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_metrics.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_role_mark.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room/room_layout_looks.dart';
import 'package:hive_flutter/hive_flutter.dart';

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
  Future<List<CharismaLevelModel>> call() async => const [];
}

/// The seat reads only the speaking and mute sets off the kit controller (the real one starts platform work that keeps the test process from ending).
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
late CharismaBloc _charisma;

Future<void> _setUpRoom({required Set<String> muted}) async {
  if (di.isRegistered<CharismaBloc>()) await di.unregister<CharismaBloc>();
  _charisma = CharismaBloc(startCharismaUC: _Start(), resetCharismaUC: _Reset(), getCharismaExtraDataUC: _Extra(), getCharismaLevelsUC: _Levels());
  di.registerSingleton<CharismaBloc>(_charisma);
  _charisma.add(UpdateCharismaEvent(data: [
    for (final id in const [7, 8, 9, 10]) CharismaModel(userId: id, total: '4.6k', position: 0, totalValue: 4600),
  ]));
  charismaBadgeEnabled.value = false;
  CharismaVisibility.visible.value = true;
  _controller.mutedParticipants.value = muted;
  RoomData.instance.utdController = _controller;
}

const double _slot = 72;

final _nameWidget = find.byWidgetPredicate((w) => w is TextScroll || (w is Text && w.key == const ValueKey('seatNameEllipsis')));

Widget _host(Widget child, {TextDirection dir = TextDirection.ltr, bool light = false}) => MediaQuery(
      data: const MediaQueryData(size: Size(360, 640)),
      child: ScreenUtilInit(
        designSize: const Size(360, 640),
        builder: (_, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'AppFont'),
          builder: (context, c) => Directionality(textDirection: dir, child: c!),
          home: RepaintBoundary(
            key: const ValueKey('golden'),
            child: Scaffold(
              backgroundColor: light ? const Color(0xFFF1EDE4) : const Color(0xFF1B1446),
              body: Align(alignment: Alignment.topCenter, child: child),
            ),
          ),
        ),
      ),
    );

/// A seat as the grid gives it: a square slot of the seat's size at the top of its 90 high cell; its name and capsule hang below the slot.
Widget _cell(Widget seat) => SizedBox(width: _slot, height: 90, child: Align(alignment: Alignment.topCenter, child: SizedBox(width: _slot, height: _slot, child: seat)));

Widget _seat(int user, String name, {AppRoomSpec spec = partyRoomSpec}) =>
    _cell(SeatAvatarWidget(userId: '$user', attributes: {'name': name, 'avatar': ''}, size: _slot, roomSpec: spec));

void main() {
  late Directory tmp;

  setUpAll(() async {
    roomSeatBadgeSlot.register(charismaSeatBadge);
    tmp = await Directory.systemTemp.createTemp('appgo_party_seat_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() async {
    await _setUpRoom(muted: {});
    RoomData.instance.room = EnterRoomModel(id: 5, ownerId: 7);
    RoomData.instance.adminsInRoom
      ..clear()
      ..['8'] = 'admin';
  });
  tearDown(() async {
    RoomData.instance.adminsInRoom.clear();
    RoomData.instance.utdController = null;
    if (di.isRegistered<CharismaBloc>()) await di.unregister<CharismaBloc>();
  });

  Finder inSeat(String user, Finder what) => find.descendant(of: find.byKey(ValueKey('seat-$user')), matching: what);

  Widget row(List<Widget> seats, {TextDirection dir = TextDirection.ltr, bool light = false}) =>
      _host(Row(mainAxisSize: MainAxisSize.min, children: seats), dir: dir, light: light);

  Widget keyed(String user, Widget seat) => KeyedSubtree(key: ValueKey('seat-$user'), child: seat);

  testWidgets('the owner has a house and an admin a blue person, in the name\'s own line; a member has none', (tester) async {
    await tester.pumpWidget(row([
      keyed('7', _seat(7, 'Sara Ahmed')),
      keyed('8', _seat(8, 'Youssef')),
      keyed('9', _seat(9, 'Mona')),
    ]));
    await tester.pump();

    expect(inSeat('7', find.byKey(const ValueKey('seatRoleOwner'))), findsOneWidget);
    expect(inSeat('7', find.byKey(const ValueKey('seatRoleAdmin'))), findsNothing);
    expect(inSeat('8', find.byKey(const ValueKey('seatRoleAdmin'))), findsOneWidget);
    expect(inSeat('9', find.byKey(const ValueKey('seatRoleOwner'))), findsNothing);
    expect(inSeat('9', find.byKey(const ValueKey('seatRoleAdmin'))), findsNothing);

    final mark = tester.getRect(inSeat('7', find.byKey(const ValueKey('seatRoleOwner'))));
    final name = tester.getRect(inSeat('7', _nameWidget));
    final face = tester.getRect(inSeat('7', find.byType(InitialsAvatar)).first);
    expect((mark.center.dy - name.center.dy).abs(), lessThan(2), reason: 'the same line as the name');
    expect(mark.right, lessThanOrEqualTo(name.left + 1), reason: 'before the name (left to right)');
    expect(mark.top, greaterThanOrEqualTo(face.bottom), reason: 'under the photo, not a badge on it');
    expect(mark.left, greaterThanOrEqualTo(tester.getRect(find.byKey(const ValueKey('seat-7'))).left - 0.5), reason: 'inside the seat');
  });

  testWidgets('the mark comes first in the reading direction: on the right in Arabic', (tester) async {
    await tester.pumpWidget(row([keyed('7', _seat(7, 'Sara Ahmed'))], dir: TextDirection.rtl));
    await tester.pump();

    final mark = tester.getRect(inSeat('7', find.byKey(const ValueKey('seatRoleOwner'))));
    final name = tester.getRect(inSeat('7', _nameWidget));
    expect(mark.left, greaterThanOrEqualTo(name.right - 1));
  });

  testWidgets('a long name is cut, the mark is not, and the line stays inside the seat', (tester) async {
    await tester.pumpWidget(row([keyed('7', _seat(7, 'A very long name that cannot fit in a seat of this width'))]));
    await tester.pump();

    final seat = tester.getRect(find.byKey(const ValueKey('seat-7')));
    final mark = tester.getRect(inSeat('7', find.byKey(const ValueKey('seatRoleOwner'))));
    final name = tester.getRect(inSeat('7', _nameWidget));
    expect(mark.size.width, greaterThanOrEqualTo(12), reason: 'the mark keeps its size');
    expect(name.right, lessThanOrEqualTo(seat.right + 0.5));
    expect(mark.left, greaterThanOrEqualTo(seat.left - 0.5));
  });

  testWidgets('an admin made while the person sits shows the mark at once (the roles changed)', (tester) async {
    await tester.pumpWidget(row([keyed('9', _seat(9, 'Mona'))]));
    await tester.pump();
    expect(inSeat('9', find.byKey(const ValueKey('seatRoleAdmin'))), findsNothing);

    RoomData.instance.adminsInRoom['9'] = 'admin';
    RoomData.instance.bumpRoleVersion();
    await tester.pump();

    expect(inSeat('9', find.byKey(const ValueKey('seatRoleAdmin'))), findsOneWidget);
  });

  testWidgets('the mico seat and an art mode\'s seat carry no mark, and the mico capsule is the mico pill', (tester) async {
    await tester.pumpWidget(row([
      keyed('7', _seat(7, 'Sara Ahmed', spec: micoRoomSpec)),
      keyed('8', _seat(8, 'Youssef', spec: const AppRoomSpec())),
    ]));
    await tester.pump();

    expect(find.byKey(const ValueKey('seatRoleOwner')), findsNothing);
    expect(find.byKey(const ValueKey('seatRoleAdmin')), findsNothing);
    expect(find.byKey(const ValueKey('charismaPartyCapsule')), findsNothing, reason: 'the capsule is the party\'s only');
  });

  testWidgets('the charisma is a capsule under the name: 16 high, black at 42%, a pink heart, the count in 12 sp', (tester) async {
    await tester.pumpWidget(row([keyed('9', _seat(9, 'Mona'))]));
    await tester.pump();

    final capsule = inSeat('9', find.byKey(const ValueKey('charismaPartyCapsule')));
    expect(capsule, findsOneWidget);
    final rect = tester.getRect(capsule);
    final name = tester.getRect(inSeat('9', _nameWidget));
    expect(rect.height, 16);
    expect(rect.top, greaterThanOrEqualTo(name.bottom), reason: 'under the name');
    final box = tester.widget<Container>(capsule).decoration! as BoxDecoration;
    expect(box.color!.a, closeTo(0.42, 0.01));
    final count = tester.widget<Text>(inSeat('9', find.text('4.6k')));
    expect(count.style!.fontSize, 12);
  });

  testWidgets('the mute stays on the photo, on its own, red with the white crossed mic', (tester) async {
    _controller.mutedParticipants.value = {'9'};
    await tester.pumpWidget(row([keyed('9', _seat(9, 'Mona'))]));
    await tester.pump();

    final seat = find.byKey(const ValueKey('seat-9'));
    final face = tester.getRect(inSeat('9', find.byType(InitialsAvatar)).first);
    final disc = find.descendant(
      of: seat,
      matching: find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration! as BoxDecoration).color == SeatRoleColors.muteDisc),
    );
    expect(disc, findsOneWidget);
    final rect = tester.getRect(disc);
    expect(rect.center.dy, lessThanOrEqualTo(face.bottom + 0.5), reason: 'on the photo');
    expect(rect.center.dx, greaterThan(face.center.dx), reason: 'the end side');
  });

  testWidgets('a long name ends in an ellipsis (not a hard cut) and the mark stays; a short one is not an ellipsis', (tester) async {
    await tester.pumpWidget(row([
      keyed('7', _seat(7, 'Sara Ahmed Mohamed Hassan')),
      keyed('9', _seat(9, 'Mona')),
    ]));
    await tester.pump();

    expect(inSeat('7', find.byKey(const ValueKey('seatNameEllipsis'))), findsOneWidget);
    final text = tester.widget<Text>(inSeat('7', find.byKey(const ValueKey('seatNameEllipsis'))));
    expect(text.overflow, TextOverflow.ellipsis);
    expect(text.maxLines, 1);
    expect(inSeat('7', find.byKey(const ValueKey('seatRoleOwner'))), findsOneWidget, reason: 'the mark is always shown');
    expect(inSeat('9', find.byKey(const ValueKey('seatNameEllipsis'))), findsNothing, reason: 'a name that fits is whole');
  });

  testWidgets('the line under the face is 16 high for every seat: with a mark or without, the capsule is at one height', (tester) async {
    await tester.pumpWidget(row([
      keyed('7', _seat(7, 'Sara')),
      keyed('8', _seat(8, 'Youssef')),
      keyed('9', _seat(9, 'Mona')),
    ]));
    await tester.pump();

    final tops = [for (final u in ['7', '8', '9']) tester.getRect(inSeat(u, find.byKey(const ValueKey('charismaPartyCapsule')))).top];
    expect(tops.toSet().length, 1, reason: 'owner, admin and member: the capsule at the same height $tops');
    final lines = [for (final u in ['7', '8', '9']) tester.getSize(find.descendant(of: find.byKey(ValueKey('seat-$u')), matching: find.byKey(const ValueKey('seatNameLine'))))];
    expect(lines.every((s) => s.height == 16), isTrue, reason: 'the line is 16 dp $lines');
  });

  testWidgets('the mute disc is 14 dp at least even on a small seat, and the white mic on it is shown', (tester) async {
    _controller.mutedParticipants.value = {'9'};
    await tester.pumpWidget(_host(SizedBox(width: 40, height: 90, child: KeyedSubtree(key: const ValueKey('seat-9'), child: SeatAvatarWidget(userId: '9', attributes: const {'name': 'Mona', 'avatar': ''}, size: 40, roomSpec: partyRoomSpec)))));
    await tester.pump();

    final disc = find.descendant(
      of: find.byKey(const ValueKey('seat-9')),
      matching: find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration! as BoxDecoration).color == SeatRoleColors.muteDisc),
    );
    expect(tester.getSize(disc).width, greaterThanOrEqualTo(14));
    final mic = tester.widget<Image>(find.descendant(of: disc, matching: find.byType(Image)));
    expect(mic.color, isNot(SeatRoleColors.muteDisc), reason: 'the mic is not the colour of its disc');
    expect(mic.width!, greaterThanOrEqualTo(14 * 0.5));
  });

  group('one role mark per seat, with the kit seat widget of the room (kit 4.2.0 draws a role mark of its own on a default seat)', () {
    // The room hands the kit an avatarBuilder (our seat), so the kit draws nothing of the seat itself, mark included: the mark is ours, once.
    Widget kitSeat(String role, AppRoomSpec spec) => _cell(UTDSeatWidget(
          seat: const SeatState(index: 1, occupantUserId: '7', attributes: {'name': 'Sara', 'avatar': ''}),
          size: _slot,
          role: role,
          avatarBuilder: (userId, size, attributes, isMuted, seatIndex, userName) =>
              SeatAvatarWidget(userId: userId, attributes: attributes, size: size, roomSpec: spec),
        ));

    for (final role in ['host', 'admin']) {
      testWidgets('$role in the party seat: ours once, the kit none', (tester) async {
        RoomData.instance.room = EnterRoomModel(id: 5, ownerId: role == 'host' ? 7 : 1);
        RoomData.instance.adminsInRoom
          ..clear()
          ..['7'] = 'admin';
        await tester.pumpWidget(_host(kitSeat(role, partyRoomSpec)));
        await tester.pump();

        expect(find.byKey(ValueKey(role == 'host' ? 'seatRoleOwner' : 'seatRoleAdmin')), findsOneWidget);
        expect(find.byKey(const ValueKey('seat-role-host')), findsNothing, reason: 'the kit house');
        expect(find.byKey(const ValueKey('seat-role-admin')), findsNothing, reason: 'the kit person');
        expect(find.byIcon(Icons.home_rounded).evaluate().length + find.byIcon(Icons.person_rounded).evaluate().length, 1);
      });

      testWidgets('$role in a mode that draws its own seat art: no second mark either', (tester) async {
        RoomData.instance.room = EnterRoomModel(id: 5, ownerId: role == 'host' ? 7 : 1);
        RoomData.instance.adminsInRoom
          ..clear()
          ..['7'] = 'admin';
        await tester.pumpWidget(_host(kitSeat(role, const AppRoomSpec())));
        await tester.pump();

        expect(find.byKey(const ValueKey('seat-role-host')), findsNothing);
        expect(find.byKey(const ValueKey('seat-role-admin')), findsNothing);
        expect(find.byKey(const ValueKey('seatRoleOwner')), findsNothing);
        expect(find.byKey(const ValueKey('seatRoleAdmin')), findsNothing);
      });
    }
  });

  group('the empty chairs', () {
    Widget empty(int index, {AppRoomSpec spec = partyRoomSpec}) =>
        _cell(EmptySeat(index: index, size: _slot, roomSpec: spec));

    testWidgets('the owner\'s chair (the first) is its own and says Host; the others say their number', (tester) async {
      await tester.pumpWidget(_host(Row(mainAxisSize: MainAxisSize.min, children: [empty(0), empty(1), empty(2)])));
      await tester.pump();

      expect(find.byKey(const ValueKey('seatHostChair')), findsNothing, reason: 'the 16-seat mode has no host chair picture any more (owner 11-27)');
      expect(tester.widget<Text>(find.byKey(const ValueKey('seatHostLabel'))).data, 'Host');
      expect(find.byKey(const ValueKey('seatNumber')), findsNWidgets(2));
      expect(find.text('2'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('1'), findsNothing, reason: 'the first seat is not «1»');
    });

    test('on a small seat the gap shrinks but is never under 2 dp, and a seat of 60 or more has the full 6', () {
      expect(SeatMetrics.forSeat(72).partyLabelGap, 6);
      expect(SeatMetrics.forSeat(60).partyLabelGap, 6);
      expect(SeatMetrics.forSeat(40).partyLabelGap, 4);
      expect(SeatMetrics.forSeat(16).partyLabelGap, 2);
      expect(SeatMetrics.forSeat(72).labelGapFor(party: false), SeatMetrics.forSeat(72).labelGap, reason: 'the base look keeps its own gap');
    });

    testWidgets('the special modes (the date, the couples, the cinema, the Arab Majlis, and the PK) have no word Host at all: their seats are numbers or have no name (owner 11-27)', (tester) async {
      // the seat of an art mode is drawn with the base spec (seatRoomSpec), whose first seat is «1», not «Host»; the ordinary modes' party spec says Host on the first
      await tester.pumpWidget(_host(Row(mainAxisSize: MainAxisSize.min, children: [empty(0, spec: const AppRoomSpec()), empty(1, spec: const AppRoomSpec())])));
      await tester.pump();
      expect(find.byKey(const ValueKey('seatHostLabel')), findsNothing);
      expect(find.text('Host'), findsNothing);
      expect(find.text('1'), findsOneWidget);

      final src = File('lib/src/features/room/presentation/component/seat_config/seat_room_spec.dart').readAsStringSync();
      expect(src.contains("const Set<String> _artModeIds = {'5', '6', '8', '9'};"), isTrue, reason: 'the cinema 5, the date 6, the Arab Majlis 8 and the couples 9 draw no Host (the PK modes join them with their branch)');
    });

    testWidgets('the mico seat keeps its own: no host chair, the number of the first seat is 1', (tester) async {
      await tester.pumpWidget(_host(Row(mainAxisSize: MainAxisSize.min, children: [empty(0, spec: micoRoomSpec)])));
      await tester.pump();

      expect(find.byKey(const ValueKey('seatHostChair')), findsNothing);
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('a locked seat says its number in the name\'s type', (tester) async {
      await tester.pumpWidget(_host(_cell(LockedSeatWidget(index: 5, size: _slot, roomSpec: partyRoomSpec))));
      await tester.pump();

      final text = tester.widget<Text>(find.text('6'));
      expect(text.style!.fontWeight, FontWeight.w600);
      expect(text.style!.shadows, isNotEmpty);
    });
  });

  // the room is a dark scene in the owner's rule, but a room with no picture takes the colour of a light theme (a developer's report, 12-02): the light one is drawn left-to-right to hold the ring of the empty chair
  for (final light in [false, true]) {
    for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
      if (light && dir == TextDirection.rtl) continue;
      final name = '${light ? 'light' : 'dark'}_${dir == TextDirection.ltr ? 'ltr' : 'rtl'}';
      testWidgets('golden: the party seats, $name room, 360 wide (host chair, owner, admin muted, member, locked, empty)', (tester) async {
        await tester.runAsync(() async {
          final font = FontLoader('AppFont')
            ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Regular.ttf'))
            ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Bold.ttf'));
          await font.load();
          final icons = FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
          await icons.load();
          // the locked and the empty seat draw pictures: put them in the image cache first, or the golden has the grey disc of a picture still loading
          for (final asset in [RoomAssets.lockSeat, RoomAssets.seat]) {
            final done = Completer<void>();
            final stream = AssetImage(asset).resolve(ImageConfiguration.empty);
            late final ImageStreamListener listener;
            listener = ImageStreamListener((_, __) => done.isCompleted ? null : done.complete(), onError: (_, __) => done.isCompleted ? null : done.complete());
            stream.addListener(listener);
            await done.future;
            stream.removeListener(listener);
          }
        });
        _controller.mutedParticipants.value = {'8'};
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_host(
          Column(mainAxisSize: MainAxisSize.min, children: [
            _cell(EmptySeat(index: 0, size: _slot, roomSpec: partyRoomSpec)),
            Row(mainAxisSize: MainAxisSize.min, children: [
              _seat(7, 'Sara Ahmed'),
              _seat(8, 'Youssef'),
              _seat(9, 'Mona'),
              _seat(10, 'Sara'),
            ]),
            Row(mainAxisSize: MainAxisSize.min, children: [
              _cell(LockedSeatWidget(index: 5, size: _slot, roomSpec: partyRoomSpec)),
              _cell(EmptySeat(index: 6, size: _slot, roomSpec: partyRoomSpec)),
              _cell(EmptySeat(index: 7, size: _slot, roomSpec: partyRoomSpec)),
            ]),
          ]),
          dir: dir,
          light: light,
        ));
        await tester.pump();
        await expectLater(find.byKey(const ValueKey('golden')), matchesGoldenFile('goldens/party_seat_$name.png'));
      });
    }
  }
}
