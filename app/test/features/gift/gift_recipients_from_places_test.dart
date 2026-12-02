import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/user_avatars.dart';
import 'package:general/src/core/widgets/image_view_widget.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_users.dart';
import 'package:general/src/features/live/presentation/live_gift_transport.dart';
import 'package:general/src/features/live/presentation/live_room_data.dart';
import 'package:general/src/features/room/presentation/gifts/transport/room_gift_transport.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart' as audio;
import 'package:utd_live_room_kit/utd_live_room_kit.dart' as live;

/// E14-4 (#352): the people the gift picker offers are plain GiftRecipients. The places build them from their kit's seats, and the
/// picture now travels as GiftRecipient.avatar instead of inside the kit participant's attributes - these pin that the picture, the
/// order and the dedupe survive the move.
void main() {
  group('the live stage', () {
    late _LiveController controller;

    setUp(() {
      LiveRoomData.instance.reset();
      controller = _LiveController();
      LiveRoomData.instance.liveController = controller;
    });

    tearDown(() => LiveRoomData.instance.reset());

    test('offers the host first with the picture the kit has, then the guests once each', () {
      controller.avatars['h1'] = 'https://img/host.png';
      controller.names['h1'] = 'Host';
      controller.seatsFake.seats.value = const [
        live.SeatState(index: 0, occupantUserId: 'h1', attributes: {'name': 'dup', 'avatar': 'https://img/dup.png'}),
        live.SeatState(index: 1, occupantUserId: 'g2', attributes: {'name': 'Gee', 'avatar': 'https://img/gee.png'}),
        live.SeatState(index: 2, occupantUserId: 'g2', attributes: {'name': 'Gee again', 'avatar': 'https://img/other.png'}),
        live.SeatState(index: 3, occupantUserId: 'g3'),
        live.SeatState(index: 4),
      ];

      final out = const LiveGiftTransport(placeId: '88', ownerId: 'h1').currentRecipients();

      expect(out, [
        {'id': 'h1', 'name': 'Host', 'avatar': 'https://img/host.png'},
        {'id': 'g2', 'name': 'Gee', 'avatar': 'https://img/gee.png'},
        {'id': 'g3', 'name': '', 'avatar': null},
      ]);
    });

    test('a host the kit has no picture for is offered without one', () {
      controller.names['h1'] = 'Host';

      final out = const LiveGiftTransport(placeId: '88', ownerId: 'h1').currentRecipients();

      expect(out.single['avatar'], isNull);
    });
  });

  test('the audio room offers its occupied mics in seat order, each with the seat picture', () {
    final controller = _AudioController();
    controller.seatsFake.seats.value = const [
      audio.SeatState(index: 5, occupantUserId: '55', attributes: {'avatar': 'https://img/five.png'}),
      audio.SeatState(index: 1),
      audio.SeatState(index: 2, occupantUserId: '22'),
      audio.SeatState(index: 0, occupantUserId: '10', attributes: {'avatar': 'https://img/ten.png'}),
    ];
    RoomData.instance.utdController = controller;
    addTearDown(() => RoomData.instance.utdController = null);

    final out = const RoomGiftTransport(placeId: '4021', ownerId: '7').currentRecipients();

    expect(out.map((r) => r['id']), ['10', '22', '55']);
    expect(out.map((r) => r['avatar']), ['https://img/ten.png', null, 'https://img/five.png']);
  });

  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('gift_recipients_hive').path));

  testWidgets('GiftUser draws the picture the recipient carries and looks the other one up', (t) async {
    final avatars = _Avatars();
    UserAvatarSources.provide(avatars);
    addTearDown(UserAvatarSources.clear);
    final transport = _Transport(const [
      GiftRecipient(id: '77', name: 'Zed', avatar: 'https://img/zed.png'),
      GiftRecipient(id: '88', name: 'Yan'),
    ]);

    await t.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(400, 800),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: GiftUser(
              transport: transport,
              containerHeight: 60,
              useModernLayout: true,
              selectedBorderColor: Colors.white,
              labelTextColor: Colors.white,
              seatNumberBackgroundColor: Colors.black,
              seatNumberTextColor: Colors.white,
              allButtonBackgroundColor: Colors.black,
              allButtonTextColor: Colors.white,
              allButtonBorderRadius: 4,
            ),
          ),
        ),
      ),
    );
    await t.pump();

    final urls = t.widgetList<ImageViewWidget>(find.byType(ImageViewWidget)).map((w) => w.url).toList();
    expect(urls, ['https://img/zed.png'], reason: 'the carried picture is drawn, nothing else');
    expect(avatars.asked, contains(88), reason: 'the recipient without a picture is looked up');
  });
}

class _LiveSeats implements live.UTDSeatController {
  @override
  final seats = ValueNotifier<List<live.SeatState>>([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _LiveController implements live.UTDRoomController {
  final avatars = <String, String>{};
  final names = <String, String>{};
  final seatsFake = _LiveSeats();

  @override
  String? avatarUrlFor(String identity) => avatars[identity];

  @override
  String displayNameFor(String identity) => names[identity] ?? '';

  @override
  live.UTDSeatController get seatController => seatsFake;

  @override
  set seatController(live.UTDSeatController value) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AudioSeats implements audio.UTDSeatController {
  @override
  final seats = ValueNotifier<List<audio.SeatState>>([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AudioController implements audio.UTDRoomController {
  final seatsFake = _AudioSeats();

  @override
  audio.UTDSeatController get seatController => seatsFake;

  @override
  set seatController(audio.UTDSeatController value) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Avatars implements UserAvatars {
  final asked = <int>[];

  @override
  String? cachedImage(int userId) => null;

  @override
  Future<Map<int, String>> imagesByIds(List<int> userIds) async {
    asked.addAll(userIds);
    return {for (final id in userIds) id: ''};
  }
}

class _Transport implements GiftTransport {
  _Transport(this.recipients);
  final List<GiftRecipient> recipients;
  final ValueNotifier<int> tick = ValueNotifier(0);

  @override
  Listenable get recipientsListenable => tick;
  @override
  List<GiftRecipient> currentRecipients() => recipients;
  @override
  int? seatOf(String userId) => null;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
