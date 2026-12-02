// ignore_for_file: implementation_imports
import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/internal_slot.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/entities/my_data_entity.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/room/presentation/component/buttom_bar/buttom_bar_widget.dart';
import 'package:general/src/features/room/presentation/component/buttom_bar/room_bar_fit.dart';
import 'package:general/src/features/room/presentation/component/buttons/basic_tool/basic_tool_dialog.dart';
import 'package:general/src/features/room/presentation/component/buttons/basic_tool/chat_button.dart';
import 'package:general/src/features/room/presentation/component/messages/messages_button/input_board_button.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room/room_controls_looks.dart';
import 'package:general/src/features/room/room_stage_looks.dart';
import 'package:general/src/features/room/room_state_manager.dart';

/// XD on Snapy 1.0.55 (2026-11-29 23:04): "Room setting bar isn't appear. Game button also". With the owner on a seat the bar held ten buttons in
/// a row that never shrinks, so the last ones (the games and the tools) were drawn past the right edge of a normal phone. Now every button of the
/// bar is either drawn whole inside the screen or a tile of the tools sheet, in every look, at 360, 412 and 480 dp, with 8, 10 and 12 buttons;
/// the tools button itself is never the one that goes; the games leave the bar after every other addon, and are then the first tile of the sheet
/// with a mark.

class _Seats implements UTDSeatController {
  _Seats(this.onSeat);

  final bool onSeat;

  @override
  final ValueNotifier<List<SeatState>> seats = ValueNotifier([]);

  @override
  bool isUserOnSeat(String userId) => onSeat;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Media implements UTDMediaController {
  @override
  final ValueNotifier<bool> isMicEnabled = ValueNotifier(false);
  @override
  final ValueNotifier<bool> isAllRemoteAudioMuted = ValueNotifier(false);
  @override
  final ValueNotifier<bool> canPublish = ValueNotifier(true);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Controller implements UTDRoomController {
  _Controller(bool onSeat) : seatController = _Seats(onSeat);

  @override
  final UTDSeatController seatController;
  @override
  final UTDMediaController mediaController = _Media();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UserBloc extends Cubit<FetchUserDataState> implements FetchUserDataBloc {
  _UserBloc() : super(const FetchUserDataState(userEntity: MyDataEntity()));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _OnRoomBloc extends Fake implements OnRoomBloc {
  @override
  void add(Object? event) {}
}

/// A stand-in for an addon's bar button, as wide as the real one ([width] in dp of the 400 dp design, or [fixed] dp), and where the real one sits.
class _Addon {
  const _Addon(this.id, this.order, {this.width = 36, this.fixed, this.newLook = RoomBarAnchor.actions, this.defaultLook = RoomBarAnchor.afterMic, this.ownerOnly = false, this.stays = false, this.keeps = false});

  final String id;
  final int order;
  final double width;
  final double? fixed;
  final RoomBarAnchor? newLook;
  final RoomBarAnchor? defaultLook;
  final bool ownerOnly;
  final bool stays;
  final bool keeps;

  Key get key => Key('addon_$id');

  InternalSlot<RoomBarButton> get slot => InternalSlot<RoomBarButton>(
        id: id,
        order: order,
        builder: RoomBarButton(
          newLook: newLook,
          defaultLook: defaultLook,
          staysInCompactBar: stays,
          keepsBarPlace: keeps,
          build: (context, viewer) => ownerOnly && !viewer.isOwner
              ? null
              : ColoredBox(key: key, color: const Color(0xFF3366FF), child: SizedBox(width: fixed ?? width.w, height: fixed ?? width.w)),
        ),
      );
}

// the real ones (PK, emoji, dice, games) at their real widths, then more addons
const _pool = [
  _Addon('pk', 10, newLook: RoomBarAnchor.actions, defaultLook: null, ownerOnly: true),
  _Addon('emoji', 20, width: 40, defaultLook: RoomBarAnchor.beforeMic, stays: true),
  _Addon('room_interactions', 30, fixed: 48),
  _Addon('room_games', 40, width: 35, keeps: true),
  _Addon('extra_1', 50),
  _Addon('extra_2', 60),
  _Addon('extra_3', 70),
  _Addon('extra_4', 80),
];

/// The looks of the room's controls and bottom bar the themes pick.
const _looks = <String, Map<String, String>>{
  // the Snapy build of 1.0.55 on the client's server: picture icons, no bottom bar look (the screenshot)
  'picture icons (Snapy 1.0.55)': {'voice_rooms.controls': 'picture_icons'},
  'snapy': {'voice_rooms.controls': 'picture_icons', 'voice_rooms.bottom_bar': 'snapy'},
  'naqi': {'voice_rooms.controls': 'picture_icons', 'voice_rooms.bottom_bar': 'naqi'},
  'classic (Naddy Star, default)': {},
  'asri': {'voice_rooms.bottom_bar': 'asri'},
  'zujaji': {'voice_rooms.bottom_bar': 'zujaji'},
  'mico': {'voice_rooms.bottom_bar': 'mico'},
};

const _owner = 9;

void _loadLanguage() => Localization.load(const Locale('en'), translations: Translations(<String, dynamic>{}));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    _loadLanguage();
    roomBarButtonSlot.clear();
    roomTools.clear();
    Look.reset();
    lookRegistry.clear();
    registerRoomControlsLooks();
    registerRoomStageLooks();
    di.registerSingleton<RoomStateManager>(RoomStateManager());
    di.registerSingleton<FetchUserDataBloc>(_UserBloc());
    di.registerSingleton<OnRoomBloc>(_OnRoomBloc());
    roomTools.register(RoomTool(
      id: 'gift',
      order: 1,
      placement: RoomToolPlacement.bottomBar,
      builder: (c, s) => ColoredBox(key: const Key('gift-tool'), color: const Color(0xFFFF9900), child: SizedBox(width: 40.w, height: 40.w)),
    ));
  });

  tearDown(() async {
    roomBarButtonSlot.clear();
    roomTools.clear();
    Look.reset();
    lookRegistry.clear();
    RoomData.instance.utdController = null;
    RoomSession.instance.reset();
    const MyDataModel().clearInstance();
    await di.reset();
  });

  /// Puts [viewer] in room 7 (owned by [_owner]) at [width] dp, with [look], and the addons of the pool that this layout shows until the bar
  /// holds [count] buttons (or only [addons] when given). Returns the addons the viewer should find, in the bar or in the sheet.
  List<_Addon> room({required Map<String, String> look, required bool owner, required bool onSeat, int? count, List<String>? addons}) {
    MyDataModel.fromJson({'id': owner ? _owner : 33, 'name': 'me'});
    RoomData.instance.room = EnterRoomModel(id: 7, ownerId: _owner);
    RoomData.instance.utdController = _Controller(onSeat);
    Look.apply(look);
    final picture = look['voice_rooms.controls'] == 'picture_icons';
    final compact = look['voice_rooms.bottom_bar'] == 'mico';
    final onMic = owner || onSeat;
    // what the layout itself draws: picture: field, speaker, (mic), gift, chat, tools; the others: field, chat, (mic), tools, gift
    final core = picture ? 5 + (onSeat ? 1 : 0) : 4 + (onMic ? 1 : 0);
    bool shows(_Addon a) {
      if (a.ownerOnly && !owner) return false;
      final anchor = picture ? a.newLook : a.defaultLook;
      if (anchor == null) return false;
      return picture || anchor != RoomBarAnchor.beforeMic || onMic;
    }

    final chosen = <_Addon>[];
    for (final a in _pool) {
      if (addons != null ? !addons.contains(a.id) : core + chosen.length >= count!) continue;
      if (!shows(a)) continue;
      // the compact bar's extras are all tiles: they still count as the buttons of the room
      chosen.add(a);
    }
    if (addons == null) expect(core + chosen.length, count, reason: 'the pool is big enough for this layout (compact: $compact)');
    for (final a in chosen) {
      roomBarButtonSlot.register(a.slot);
    }
    return chosen;
  }

  Future<void> pumpBar(WidgetTester t, double width) async {
    t.view.physicalSize = Size(width, width * 2.2);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(400, 900),
      builder: (_, __) => const MaterialApp(home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: ButtomBarWidget()))),
    ));
    await t.pump();
  }

  Future<void> pumpSheet(WidgetTester t, {required bool owner}) async {
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(400, 900),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: BasicToolDialog(
              roomData: EnterRoomModel(id: 7, ownerId: _owner),
              ownerId: '$_owner',
              userId: owner ? '$_owner' : '33',
              isOnMic: owner,
              isAdmin: false,
            ),
          ),
        ),
      ),
    ));
    await t.pump();
  }

  /// Drawn whole inside the screen, and a touch on it reaches it.
  bool whole(WidgetTester t, Finder f, double width) {
    if (f.evaluate().length != 1) return false;
    final r = t.getRect(f);
    return r.left >= -0.5 && r.right <= width + 0.5 && f.hitTestable().evaluate().isNotEmpty;
  }

  Future<void> everyButtonReachable(WidgetTester t, {required double width, required List<_Addon> addons, required bool owner, required bool onSeat, required Map<String, String> look}) async {
    await pumpBar(t, width);
    expect(t.takeException(), isNull, reason: 'the bar lays out without overflowing');

    final picture = look['voice_rooms.controls'] == 'picture_icons';
    final compact = look['voice_rooms.bottom_bar'] == 'mico';
    // the room's own buttons are always in the bar, whole: the tools button above all (it is where the others go)
    final core = <String, Finder>{
      'message field': find.byType(AudioRoomInRoomMessageInputBoardButton),
      'chat': find.byType(ChatButton),
      'tools': find.byType(BasicToolButton),
      'gift': find.byKey(const Key('gift-tool')),
      if (picture) 'speaker': find.byType(SpeakerButton),
      if (owner || onSeat) 'microphone': find.byType(MicrophoneButton),
    };
    for (final MapEntry(:key, :value) in core.entries) {
      expect(value, findsOneWidget, reason: '$key is in the bar');
      final r = t.getRect(value);
      expect(r.left >= -0.5 && r.right <= width + 0.5, isTrue, reason: '$key is drawn whole inside the $width dp screen ($r)');
    }

    final inBar = {for (final a in addons) if (whole(t, find.byKey(a.key), width)) a.id};

    // the games leave the bar only after every other addon of a bar that is not the compact one
    final games = addons.where((a) => a.keeps).toList();
    if (!compact && games.isNotEmpty && !inBar.contains(games.single.id)) {
      expect(inBar, isEmpty, reason: 'the games left the bar while ${inBar.join(', ')} stayed');
    }

    await pumpSheet(t, owner: owner);
    expect(t.takeException(), isNull);
    for (final a in addons) {
      final inSheet = find.byKey(a.key).evaluate().isNotEmpty;
      expect(inBar.contains(a.id) || inSheet, isTrue, reason: '${a.id} is neither in the bar nor in the tools sheet');
      expect(inBar.contains(a.id) && inSheet, isFalse, reason: '${a.id} is in the bar and again in the sheet');
    }

    // the games the bar had no room for: the first tile of the sheet, with the mark
    if (!compact && games.isNotEmpty && !inBar.contains(games.single.id)) {
      final grid = t.widget<GridView>(find.byType(GridView));
      final first = (grid.childrenDelegate as SliverChildBuilderDelegate).builder(t.element(find.byType(GridView)), 0);
      expect(first, isA<Center>());
      final tile = (first! as Center).child;
      expect(tile, isA<RoomBarMovedTile>(), reason: 'the moved games are the first tile');
      expect(((tile! as RoomBarMovedTile).child as ColoredBox).key, games.single.key);
      expect(find.byKey(const ValueKey('room_bar_moved_mark')), findsOneWidget);
    } else {
      expect(find.byKey(const ValueKey('room_bar_moved_mark')), findsNothing, reason: 'no mark when the games are in the bar (or the bar is the compact one)');
    }
  }

  for (final MapEntry(key: name, value: look) in _looks.entries) {
    group(name, () {
      for (final width in const [360.0, 412.0, 480.0]) {
        for (final count in const [8, 10, 12]) {
          testWidgets('$width dp, the owner on a seat with $count buttons: each is whole in the bar or a tile of the tools sheet', (t) async {
            final addons = room(look: look, owner: true, onSeat: true, count: count);
            await everyButtonReachable(t, width: width, addons: addons, owner: true, onSeat: true, look: look);
          });
        }

        testWidgets('$width dp, a visitor off the seats with fewer buttons: each is whole in the bar or a tile of the tools sheet', (t) async {
          final addons = room(look: look, owner: false, onSeat: false, addons: const ['pk', 'emoji', 'room_interactions', 'room_games']);
          await everyButtonReachable(t, width: width, addons: addons, owner: false, onSeat: false, look: look);
        });
      }
    });
  }

  testWidgets('the client screen (picture icons, owner on a seat, PK, emoji, dice, games at 360 dp): the games stay in the bar while there is room for them and the tools are whole', (t) async {
    const look = {'voice_rooms.controls': 'picture_icons'};
    room(look: look, owner: true, onSeat: true, addons: const ['pk', 'emoji', 'room_interactions', 'room_games']);
    await pumpBar(t, 360);
    expect(t.takeException(), isNull);
    expect(whole(t, find.byType(BasicToolButton), 360), isTrue, reason: 'the tools button (the room settings) is whole');
    expect(whole(t, find.byKey(const Key('addon_room_games')), 360), isTrue, reason: 'the games keep their place: another addon left first');
    expect(roomBarOverflow.hidden, isNotEmpty, reason: 'ten buttons do not fit 360 dp: something went to the sheet');
    expect(roomBarOverflow.hidden.contains('room_games'), isFalse);
  });

  testWidgets('an Arabic page: the bar reads right to left and still fits', (t) async {
    const look = {'voice_rooms.controls': 'picture_icons'};
    room(look: look, owner: true, onSeat: true, count: 12);
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(400, 900),
      builder: (_, __) => const MaterialApp(
        home: Directionality(textDirection: TextDirection.rtl, child: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: ButtomBarWidget()))),
      ),
    ));
    await t.pump();
    expect(t.takeException(), isNull);
    final tools = t.getRect(find.byType(BasicToolButton));
    final chat = t.getRect(find.byType(ChatButton));
    expect(tools.left >= 0, isTrue);
    expect(tools.left < chat.left, isTrue, reason: 'the tools are at the end of the row: the left on an Arabic page');
  });

  // review (Taha, 11-30): the answer of a bar that is gone stayed behind, and the sheet of the next room showed a button that was in the bar too
  testWidgets('another room after a full bar: the new bar tells that nothing left it, and no button is in the bar and in the sheet at once', (t) async {
    const look = {'voice_rooms.controls': 'picture_icons'};
    room(look: look, owner: true, onSeat: true, count: 12);
    await pumpBar(t, 320);
    expect(roomBarOverflow.hidden, contains('room_interactions'), reason: 'twelve buttons at 320 dp: the dice left the bar');
    await t.pumpWidget(const SizedBox());

    // a visitor in another room, with only the dice: everything fits
    roomBarButtonSlot.clear();
    final addons = room(look: look, owner: false, onSeat: false, addons: const ['room_interactions']);
    await everyButtonReachable(t, width: 480, addons: addons, owner: false, onSeat: false, look: look);
    expect(roomBarOverflow.hidden, isEmpty);
  });

  testWidgets('a look changed in the room after a full bar: the bar of the new look tells its own answer', (t) async {
    room(look: const {'voice_rooms.controls': 'picture_icons'}, owner: true, onSeat: true, count: 12);
    await pumpBar(t, 320);
    expect(roomBarOverflow.hidden, isNotEmpty);
    roomBarButtonSlot.clear();
    room(look: const {}, owner: false, onSeat: false, addons: const ['room_interactions']);
    await t.pump();
    expect(find.byKey(const Key('addon_room_interactions')).hitTestable(), findsOneWidget, reason: 'the dice fit the classic bar');
    expect(roomBarOverflow.hidden, isEmpty, reason: 'the classic bar told that nothing left it');
  });

  /// The buttons of the bar as it lays them out (the row of the bar, its children left to right).
  List<Rect> laidOut(WidgetTester t, {required bool compact}) {
    final row = compact
        ? t.renderObject<RenderBox>(find.descendant(of: find.byType(ButtomBarWidget), matching: find.byType(Row)).first)
        : t.renderObject<RenderBox>(find.byKey(const ValueKey('room_bar_fit')));
    final out = <Rect>[];
    row.visitChildren((c) {
      final b = c as RenderBox;
      out.add(b.localToGlobal(Offset.zero) & b.size);
    });
    return out..sort((a, b) => a.left.compareTo(b.left));
  }

  // review (Taha, 11-30): where the buttons sit in a bar where they all fit is what it always was, the space shared round them as spaceAround
  for (final MapEntry(key: name, value: look) in {
    'classic': const <String, String>{},
    'asri': const {'voice_rooms.bottom_bar': 'asri'},
    'zujaji': const {'voice_rooms.bottom_bar': 'zujaji'},
    'mico': const {'voice_rooms.bottom_bar': 'mico'},
  }.entries) {
    testWidgets('$name at 412 dp, every button fits: the space is shared round them as it always was (half a gap at each end)', (t) async {
      room(look: look, owner: true, onSeat: true, addons: const ['room_interactions']);
      await pumpBar(t, 412);
      expect(t.takeException(), isNull);
      if (name != 'mico') expect(roomBarOverflow.hidden, isEmpty, reason: 'nothing left the bar');
      final compact = name == 'mico';
      final bar = compact
          ? t.getRect(find.descendant(of: find.byType(ButtomBarWidget), matching: find.byType(Row)).first)
          : t.getRect(find.byKey(const ValueKey('room_bar_fit')));
      final buttons = laidOut(t, compact: compact);
      expect(buttons.length, greaterThanOrEqualTo(5));
      final gaps = [for (var i = 1; i < buttons.length; i++) buttons[i].left - buttons[i - 1].right];
      for (final g in gaps) {
        expect(g, closeTo(gaps.first, 0.5), reason: 'the same gap between every two buttons: $gaps');
      }
      expect(buttons.first.left - bar.left, closeTo(gaps.first / 2, 0.5), reason: 'half a gap before the first');
      expect(bar.right - buttons.last.right, closeTo(gaps.first / 2, 0.5), reason: 'half a gap after the last');
    });
  }
}
