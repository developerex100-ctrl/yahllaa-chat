// The VIP plate on a row of the room's rank sheet is drawn from a height and the shape the server sent (`vip_aspect`, width / height):
// fitted, never stretched into a 25 x 25 square.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/data/model/room_top_user_model.dart';
import 'package:general/src/features/room/presentation/component/room_header/rank_room/view/rank_room_page.dart';
import 'package:general/src/features/room/presentation/component/room_header/rank_room/view/room_rank_vip_badge.dart';
import 'package:general/src/features/vip/presentation/view/components/vip_badge.dart';

const _plate = 'https://example.test/vip.png';

RoomTopUserModel _row({Object? aspect, String img = _plate}) => RoomTopUserModel.fromJson({
      'user_id': 1001,
      'uid': '5001',
      'rank': 4,
      'name': 'User',
      'avatar': '',
      'type_user': 0,
      'vip_level_img': img,
      if (aspect != null) 'vip_aspect': aspect,
      'sender_level_img': '',
      'receiver_level_img': '',
      'achievement_images': <dynamic>[],
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('room_rank_vip_aspect_hive_');
    Hive.init(hiveDir.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      hiveDir.deleteSync(recursive: true);
    } on FileSystemException {
      // The temp folder is the OS's to clean.
    }
  });

  test('the args carry the shape the server sent and no width', () {
    final args = roomRankVipBadgeArgs(_row(aspect: 2.5).extras, 25);
    expect(args['aspect'], 2.5);
    expect(args['height'], 25);
    expect(args.containsKey('width'), isFalse);
    expect(args['image'], _plate);
  });

  test('no shape told, or a bad one: no aspect key (the badge draws its own 3:1)', () {
    expect(roomRankVipBadgeArgs(_row().extras, 25).containsKey('aspect'), isFalse);
    expect(roomRankVipBadgeArgs(_row(aspect: 0).extras, 25).containsKey('aspect'), isFalse);
    expect(roomRankVipBadgeArgs(_row(aspect: 'x').extras, 25).containsKey('aspect'), isFalse);
  });

  for (final (aspect, expected) in <(Object?, double)>[(4.0, 4), (1.0, 1), ('2.5', 2.5), (null, 3)]) {
    testWidgets('a row of the sheet draws the plate as height x aspect ($aspect)', (tester) async {
      Places.clear();
      Places.register('vip.badge', vipBadgeEntry);
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(360, 800),
          builder: (_, __) => AppLook(
            builder: (context, l) => MaterialApp(
              theme: l.theme,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: UserInfoRankWidget(userTopEntity: _row(aspect: aspect), index: 4, isSender: true, isRoom: false),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      final badge = find.byType(VipBadge);
      expect(badge, findsOneWidget);
      expect(tester.widget<VipBadge>(badge).width, isNull, reason: 'no fixed width is sent');
      final size = tester.getSize(badge);
      expect(size.width, closeTo(size.height * expected, 0.01), reason: 'the plate is not stretched');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
    });
  }
}
