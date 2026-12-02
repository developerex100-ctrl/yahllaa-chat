import 'package:general/src/features/gift/domain/entities/gifts_entity.dart';
import 'package:general/src/features/gift/gift_types.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/domain/gift_lucky_port.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/live/presentation/live_gift_transport.dart';
import 'package:general/src/features/live/presentation/live_room_data.dart';
import 'package:general/src/features/moment/presentation/moment_gift_transport.dart';
import 'package:general/src/features/reels/presentation/reel_gift_transport.dart';
import 'package:general/src/features/room/presentation/gifts/transport/room_gift_transport.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_bottom_bar.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_user_only.dart';
import 'package:general/src/features/gift/presentation/view/gift_sheet_page.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_users.dart';
import 'package:general/src/features/room/room.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart' show UTDTokenDeniedException;

/// WHAT EACH SURFACE OFFERS.
///
/// The gift sheet is one screen over four very different places, so every
/// affordance it draws has to be answered by the place, not guessed from
/// wherever the app happens to be. Two of those answers are pinned here.
///
///  * THE SEAT BADGE. A live broadcast is a video tile, not a numbered seat
///    grid; a moment and a reel seat nobody at all. The row used to ask the
///    AUDIO kit directly, and `(null ?? -1) + 1` printed a seat "0" under the
///    recipient in every one of them.
///
///  * THE LUCKY-GIFT LOCK. Lucky gifts fly to a seat, so only a place that
///    seats people offers them. The lock has to be a property of the place,
///    read the same way on all three axes: the category tab, the Most Used tab
///    - and the send button, which took the branch on the GIFT TYPE alone and
///    never asked where it was sending.
void main() {
  late Directory tmp;

  setUpAll(() async {
    // ColorManager consults the panel body-theme flags in Hive; an open, empty
    // box is the normal path. Same setup as palette_decoupling_test.
    tmp = await Directory.systemTemp.createTemp('appgo_gift_surface_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    // The lucky gifts add-on is installed in the app: the sheet only offers the
    // lucky path where this port exists AND the place seats people.
    GiftLucky.provide(_FakeLuckyPort());
    RoomData.instance.room = EnterRoomModel();
    RoomData.instance.utdController = null;
    LiveRoomData.instance.reset();
    GiftUser.userSelected.value.clear();
    GiftUserOnly.userSelected = '';
    GiftScreen.chosenGift = null;
    GiftBottomBar.giftType = TypeGift.normal;
  });

  tearDown(() {
    GiftLucky.reset();
    RoomData.instance.utdController = null;
    GiftScreen.chosenGift = null;
    GiftBottomBar.giftType = TypeGift.normal;
  });

  /// A room of nine mics with [occupants] on them, keyed by 0-based seat
  /// index. Laid out through the kit's OWN seat controller - the object the
  /// transport reads - so nothing here can agree with the transport by
  /// accident.
  void seatRoom(Map<int, String> occupants) {
    final controller = UTDRoomController(tokenProvider: (_) async => throw const UTDTokenDeniedException());
    controller.seatController.seats.value = List.generate(
      9,
      (i) => SeatState(index: i, occupantUserId: occupants[i]),
    );
    RoomData.instance.utdController = controller;
  }

  // ===========================================================================
  group('the seat badge is drawn only where there are numbered seats', () {
    /// Any Text that is a bare number — the badge and nothing else in this row.
    final numberBadge = find.byWidgetPredicate(
      (w) => w is Text && RegExp(r'^\d+$').hasMatch(w.data ?? ''),
      description: 'a numeric seat badge',
    );

    Future<void> pumpRow(WidgetTester tester, GiftTransport transport) async {
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            home: Scaffold(
              body: GiftUserOnly(
                userId: '42',
                userImage: '',
                userName: 'Someone',
                transport: transport,
                selectedBorderColor: PinnedColors.gold,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('a numbered seat is shown as its 1-based number',
        (tester) async {
      await pumpRow(tester, _SeatStub(3));

      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('no seat number means no badge, not a badge reading 0',
        (tester) async {
      await pumpRow(tester, _SeatStub(null));

      expect(numberBadge, findsNothing);
    });

    testWidgets('a live broadcast draws no seat badge', (tester) async {
      // The real transport, with the live exactly as a test has it: no kit,
      // no seats. The old row asked the AUDIO kit and printed "0" here.
      await pumpRow(
        tester,
        _t(const LiveGiftTransport(placeId: '88123', ownerId: '7')),
      );

      expect(numberBadge, findsNothing);
    });

    testWidgets('a moment draws no seat badge', (tester) async {
      await pumpRow(
        tester,
        _t(const MomentGiftTransport(placeId: 'moment-55', ownerId: '7')),
      );

      expect(numberBadge, findsNothing);
    });

    testWidgets('a reel draws no seat badge', (tester) async {
      await pumpRow(
        tester,
        _t(const ReelGiftTransport(placeId: 'reel-31', ownerId: '7')),
      );

      expect(numberBadge, findsNothing);
    });

    testWidgets('an audio room draws no badge under someone off the mics',
        (tester) async {
      // The place that DOES have numbered seats, over a real seat layout this
      // user is not in - the sheet a PROFILE opens (`isSingleUser: true`) on a
      // listener in the audience. This is where "0" survived: the fix moved the
      // "no seat" answer into the transport, and the room transport answered
      // `(indexWhere ?? -1) + 1` - zero - instead of giving it.
      seatRoom({0: '11', 2: '77'});

      await pumpRow(
        tester,
        _t(const RoomGiftTransport(placeId: '4021', ownerId: '7')),
      );

      expect(numberBadge, findsNothing);
    });

    testWidgets('a place with numbered seats draws the seat number under someone on a seat',
        (tester) async {
      await pumpRow(
        tester,
        _t(PlaceGiftTransport({
          'placeId': '4021',
          'ownerId': '7',
          'seatOf': (String id) => id == '42' ? 3 : null,
        })),
      );

      expect(find.text('3'), findsOneWidget);
    });
  });

  // ===========================================================================
  group('a place without numbered seats answers null, not a seat', () {
    test('the live stage has no seat numbers', () {
      expect(
        _t(const LiveGiftTransport(placeId: '88123', ownerId: '7'))
            .seatOf('42'),
        isNull,
      );
    });

    test('a moment has no seat numbers', () {
      expect(
        _t(const MomentGiftTransport(placeId: 'moment-55', ownerId: '7'))
            .seatOf('42'),
        isNull,
      );
    });

    test('a reel has no seat numbers', () {
      expect(
        _t(const ReelGiftTransport(placeId: 'reel-31', ownerId: '7'))
            .seatOf('42'),
        isNull,
      );
    });
  });

  // ===========================================================================
  group('the audio room names a seat only for someone on a mic', () {
    const room = RoomGiftTransport(placeId: '4021', ownerId: '7');

    test('a listener in the audience has no seat, and no seat is not seat 0',
        () {
      seatRoom({0: '11', 2: '77'});

      expect(room.seatNumberFor('42'), isNull);
      // Zero was the old answer for everyone off the mics, and it is also a
      // perfectly good seat number to the row that prints it.
      expect(room.seatNumberFor('42'), isNot(0));
    });

    test('a sheet opened where no room is joined has no seat either', () {
      // The other half of the same expression: there is no kit at all outside a
      // room, and `?? -1` fed that same `+ 1`.
      RoomData.instance.utdController = null;

      expect(room.seatNumberFor('42'), isNull);
    });

    test('the first mic is seat 1, so the numbering did not shift', () {
      seatRoom({0: '42'});

      expect(room.seatNumberFor('42'), 1);
    });

    test('the gift sheet reads the seat under the key the base asks for: seatOf', () {
      seatRoom({0: '11', 2: '42'});

      // The base reads `seatOf` (gift_transport.dart); the room used to publish `seatNumberFor`, so no seat number ever reached the sheet.
      expect(room.values.containsKey('seatOf'), isTrue);
      expect(room.values.containsKey('seatNumberFor'), isFalse);
      expect(_t(room).seatOf('42'), 3);
      expect(_t(room).seatOf('99'), isNull);
    });

    test('a later mic keeps its own 1-based number', () {
      seatRoom({0: '11', 2: '42'});

      expect(room.seatNumberFor('42'), 3);
    });
  });

  // ===========================================================================
  group('lucky gifts are offered only where a candy has a seat to fly to', () {
    test('the audio room offers them', () {
      expect(
        _t(const RoomGiftTransport(placeId: '4021', ownerId: '7'))
            .supportsLuckyGifts,
        isTrue,
      );
    });

    test('the live broadcast offers them', () {
      expect(
        _t(const LiveGiftTransport(placeId: '88123', ownerId: '7'))
            .supportsLuckyGifts,
        isTrue,
      );
    });

    test('a moment does not', () {
      expect(
        _t(const MomentGiftTransport(placeId: 'moment-55', ownerId: '7'))
            .supportsLuckyGifts,
        isFalse,
      );
    });

    test('a reel does not', () {
      expect(
        _t(const ReelGiftTransport(placeId: 'reel-31', ownerId: '7'))
            .supportsLuckyGifts,
        isFalse,
      );
    });

    test('a feed place has one recipient and nothing to watch', () {
      // The same two places that refuse lucky gifts are the two with a fixed
      // recipient — this is the property that makes them seat nobody.
      for (final t in <GiftTransport>[
        _t(const MomentGiftTransport(placeId: 'moment-55', ownerId: '7')),
        _t(const ReelGiftTransport(placeId: 'reel-31', ownerId: '7')),
      ]) {
        expect(t.hasFixedRecipient, isTrue);
        expect(t.currentRecipients(), isEmpty);
        expect(t.recipientsListenable, same(noRecipientUpdates));
      }
    });

    test('a seated place lets the sender pick', () {
      expect(
        _t(const RoomGiftTransport(placeId: '4021', ownerId: '7'))
            .hasFixedRecipient,
        isFalse,
      );
      expect(
        _t(const LiveGiftTransport(placeId: '88123', ownerId: '7'))
            .hasFixedRecipient,
        isFalse,
      );
    });
  });

  // ===========================================================================
  // The lock decides what the CATALOG shows. It did not decide what the SEND
  // BUTTON does: that read the gift type alone and called the ROOM's lucky
  // endpoint with whatever id the sheet was carrying - a moment id, a reel id -
  // so the two catalog filters were the only thing standing between a lucky
  // gift and a place that seats nobody.
  //
  // The server refuses a lucky id on the moment and the reel endpoints as well
  // (backend 7753a0b), and refuses to draw an ordinary gift on the lucky engine
  // (2ebfe97). This is the second belt over those, not a replacement for them:
  // a client is never a guard.
  group('the send button takes the lucky path only where the place has one',
      () {
    const luckyGift = GiftsEntity(id: 51, type: 'lucky_gift', price: 100);
    const normalGift = GiftsEntity(id: 7, type: 'normal', price: 100);

    final room = _t(const RoomGiftTransport(placeId: '4021', ownerId: '7'));
    final live = _t(const LiveGiftTransport(placeId: '88123', ownerId: '7'));
    final moment = _t(const MomentGiftTransport(placeId: 'moment-55', ownerId: '7'));
    final reel = _t(const ReelGiftTransport(placeId: 'reel-31', ownerId: '7'));

    test('a lucky gift in an audio room takes it', () {
      GiftScreen.chosenGift = luckyGift;

      expect(GiftBottomBar.takesLuckyPath(room), isTrue);
    });

    test('a lucky gift in a live broadcast takes it', () {
      GiftScreen.chosenGift = luckyGift;

      expect(GiftBottomBar.takesLuckyPath(live), isTrue);
    });

    test('the same lucky gift on a moment does not', () {
      GiftScreen.chosenGift = luckyGift;

      // The branch hands LuckyGiftService the sheet's transport, and the lucky
      // endpoint writes its placeId into the ROOM field. Taken here, that field
      // would carry 'moment-55'.
      expect(GiftBottomBar.takesLuckyPath(moment), isFalse);
    });

    test('the same lucky gift on a reel does not', () {
      GiftScreen.chosenGift = luckyGift;

      expect(GiftBottomBar.takesLuckyPath(reel), isFalse);
    });

    test('the lucky TAB alone does not open the path on a feed place', () {
      // The other half of the condition, and the half no catalog filter
      // touches: the branch is also taken when the OPEN TAB is the lucky
      // category, whatever gift is chosen.
      GiftBottomBar.giftType = TypeGift.lucky;
      GiftScreen.chosenGift = normalGift;

      expect(GiftBottomBar.takesLuckyPath(moment), isFalse);
      expect(GiftBottomBar.takesLuckyPath(reel), isFalse);
      expect(GiftBottomBar.takesLuckyPath(room), isTrue,
          reason: 'a seated place still reaches the lucky path from the tab');
    });

    test('an ordinary gift in a seated place still takes the normal path', () {
      GiftScreen.chosenGift = normalGift;

      expect(GiftBottomBar.takesLuckyPath(room), isFalse);
      expect(GiftBottomBar.takesLuckyPath(live), isFalse);
    });

    test('nothing chosen yet takes nothing', () {
      expect(GiftBottomBar.takesLuckyPath(room), isFalse);
      expect(GiftBottomBar.takesLuckyPath(moment), isFalse);
    });
  });

  // ===========================================================================
  // The lock above is only worth anything if EVERY place that reads it reads it
  // the same way. They are independent `where` clauses in different files, and
  // a lucky gift reaching the Most Used tab of a reel would once have been
  // sendable there even with the category tab hidden. So the wiring itself is
  // asserted too, out of the source.
  group('every lucky filter asks the place, never the app state', () {
    List<File> dartFiles() => Directory('lib/src')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();

    /// Places that name the lucky type without asking the transport, and why
    /// that is understood rather than a filter someone forgot. This set may
    /// only shrink; a NEW entry means a new way into the lucky path that the
    /// destination was never consulted about.
    ///
    /// It has shrunk once. `gift_bottom_bar.dart` was here because the SEND
    /// branch was taken on the gift type alone; it asks the transport first
    /// now, so it is scanned like every other reader.
    const namesLuckyWithoutAskingThePlace = <String, String>{
      'gift_types.dart': 'The type registry itself - the constant and the parser '
          'that turns the wire string into TypeGift.lucky. It is what the '
          'filters compare against, not a filter.',
    };

    test('every lucky-gift decision branches on supportsLuckyGifts', () {
      // The category filter is `item.type == 'lucky_gift'` -> keep/drop; the
      // Most Used filter is `g.type != 'lucky_gift'`; the send button is
      // `takesLuckyPath`. All three must resolve through the transport flag,
      // and one that asked "which screen am I on" (RoomData, isInVideoRoom,
      // ConstantsManager) would be the regression.
      final offenders = <String>[];

      for (final f in dartFiles()) {
        final src = f.readAsStringSync();
        if (!src.contains("'lucky_gift'")) continue;
        // The transports themselves declare the flag; they are the answer,
        // not a reader of it.
        if (f.path.endsWith('gift_transport.dart')) continue;
        // The add-on registers its own category; the sheet is what asks the place.
        if (f.path.replaceAll(r'\', '/').contains('features/lucky_gift/')) continue;
        if (namesLuckyWithoutAskingThePlace.keys
            .any((name) => f.path.endsWith(name))) {
          continue;
        }

        final lines = src.split('\n');
        for (var i = 0; i < lines.length; i++) {
          if (!lines[i].contains("'lucky_gift'")) continue;
          // The decision may sit a few lines either side of the type check.
          final window = lines
              .sublist((i - 6).clamp(0, lines.length),
                  (i + 6).clamp(0, lines.length))
              .join('\n');
          if (window.contains('supportsLuckyGifts') ||
              window.contains('GiftLucky.offeredOn') ||
              window.contains('includeLucky')) {
            continue;
          }
          offenders.add('${f.path}:${i + 1}: ${lines[i].trim()}');
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'a lucky-gift decision was made from something other than the '
            'place it is sending to',
      );
    });

    test('the understood lucky-type sites are still only the registry', () {
      final naming = <String>{};

      for (final f in dartFiles()) {
        if (f.path.endsWith('gift_transport.dart')) continue;
        if (!f.readAsStringSync().contains("'lucky_gift'")) continue;
        final name = f.path.split(RegExp(r'[\\/]')).last;
        if (namesLuckyWithoutAskingThePlace.containsKey(name)) naming.add(name);
      }

      expect(naming, namesLuckyWithoutAskingThePlace.keys.toSet(),
          reason: 'the ledger of lucky-type sites that never ask the place '
              'may only shrink');
    });

    test('includeLucky is only ever fed the transport flag', () {
      final wrong = <String>[];

      for (final f in dartFiles()) {
        final src = f.readAsStringSync();
        for (final m
            in RegExp(r'includeLucky:\s*([^,\n]+)').allMatches(src)) {
          final value = m.group(1)!.trim();
          if (value != 'transport.supportsLuckyGifts' &&
              value != 'GiftLucky.offeredOn(transport)') {
            wrong.add('${f.path}: includeLucky: $value');
          }
        }
      }

      expect(
        wrong,
        isEmpty,
        reason: 'the Most Used tab must mirror the category filter exactly - '
            'a lucky gift already in Most Used is sendable from a place that '
            'hides the lucky category',
      );
    });
  });
}

/// A place whose only interesting answer is its seat number.
class _SeatStub implements GiftTransport {
  final int? seat;

  _SeatStub(this.seat);

  @override
  String get placeId => 'p';
  @override
  String get ownerId => '7';
  @override
  int? get luckyWinAnnounceThreshold => null;
  @override
  bool get supportsLuckyGifts => true;
  @override
  bool get hasFixedRecipient => false;
  @override
  Listenable get recipientsListenable => noRecipientUpdates;
  @override
  List<GiftRecipient> currentRecipients() => const [];
  @override
  int? seatOf(String userId) => seat;
  @override
  GiftSender? get customSend => send;
  ResultFuture<GiftSendReceipt> send(GiftSendRequest request) async =>
      const Right(GiftSendReceipt('ok'));
  @override
  bool get serverPublishesGiftFrame => true;
  @override
  void creditLocalSend(GiftSendRequest request) {}
}

/// The add-on's seat in the sheet; nothing here is drawn or sent.
class _FakeLuckyPort implements GiftLuckyPort {
  @override
  Widget wrapSendErrors(Widget child) => child;

  @override
  Widget candy({
    required GiftTransport transport,
    required bool showData,
    required List<Color> gradientColors,
  }) =>
      const SizedBox.shrink();

  @override
  void startCombo(GiftTransport transport) {}

  @override
  void endCombo() {}
}

/// The gift feature's transport over the values the place hands it.
GiftTransport _t(Object surface) =>
    PlaceGiftTransport((surface as dynamic).values as Map<String, Object?>);
