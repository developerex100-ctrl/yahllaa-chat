// The VIP plate of a ranking row is drawn from a height and the shape the server sent (`vip_aspect`, width / height): fitted, never
// stretched, never from a fixed width. The three places of the ranking that used to send a width (the podiums of the two skins and the old rows) are measured here on the narrow frame, left to right and right to left.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/data/model/user_top_model.dart';
import 'ranking_server_fake.dart';
import 'package:general/src/features/ranking/domain/entities/user_top_entity.dart';
import 'package:general/src/features/ranking/presentation/old_ranking/old_rank_screen.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_podium.dart';
import 'package:general/src/features/ranking/presentation/widgets/rank_vip_badge.dart';
import 'package:general/src/features/ranking/ranking_colors.dart';
import 'package:general/src/features/vip/presentation/view/components/vip_badge.dart';

const _plate = 'https://example.test/vip.png';

/// A row as the server answers it (`rankingRow`, read by the real `UserTopModel`): `vip_level_img` and `vip_aspect` at the top of the row.
UserTopEntity _user(int id, {Object? aspect, bool asBlock = false, int rank = 1}) {
  final json = rankingRow(rank, 'User$id', vipImg: _plate, vipAspect: asBlock ? null : aspect)
    ..['user_id'] = id
    ..['sender_level_img'] = 'https://example.test/s.png'
    ..['receiver_level_img'] = 'https://example.test/r.png';
  if (asBlock && aspect != null) json['vip'] = {'vip_aspect': aspect};
  return UserTopModel.fromJson(json);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory hiveDir;

  setUpAll(() async {
    final loader = FontLoader('AppFont');
    for (final w in ['Regular', 'Medium', 'Bold']) {
      final f = File('assets/fonts/app/NotoSans-$w.ttf');
      loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    }
    await loader.load();
    hiveDir = Directory.systemTemp.createTempSync('ranking_vip_aspect_hive_');
    Hive.init(hiveDir.path);
    await Hive.openBox(KeysManager.USER_BOX);
    await Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, 'en');
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      hiveDir.deleteSync(recursive: true);
    } on FileSystemException {
      // The temp folder is the OS's to clean.
    }
  });

  setUp(() {
    Places.clear();
    Places.register('vip.badge', vipBadgeEntry);
  });

  Future<void> pump(WidgetTester tester, Widget body, {bool rtl = false}) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(360, 800),
        builder: (_, __) => AppLook(
          builder: (context, l) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: l.theme,
            builder: (ctx, w) => Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: w!),
            home: Scaffold(body: SingleChildScrollView(child: body)),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> letGo(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  }

  /// The plate is exactly height x aspect (3 when nobody told), and nothing overflowed.
  void expectShape(WidgetTester tester, double height, double aspect, String where) {
    expect(tester.takeException(), isNull, reason: '$where draws without overflow');
    final badge = find.byType(VipBadge);
    expect(badge, findsOneWidget, reason: where);
    expect(tester.widget<VipBadge>(badge).width, isNull, reason: '$where sends no fixed width');
    expect(tester.widget<VipBadge>(badge).boxFit, isNot(BoxFit.fill), reason: '$where does not ask for fill');
    final image = find.descendant(of: badge, matching: find.byType(ImageViewWidget));
    expect(tester.widget<ImageViewWidget>(image).boxFit, BoxFit.contain, reason: '$where fits the plate, never stretches it');
    final size = tester.getSize(badge);
    expect(size.height, closeTo(height, 0.01), reason: where);
    expect(size.width, closeTo(height * aspect, 0.01), reason: '$where: the plate is not stretched');
  }

  // The room the first place leaves a plate: the row of 150 less its two level plates of 30.
  const room = 90.0;

  final shapes = <(String, Object?, bool, double)>[
    ('wide 4:1', 4.0, false, 4),
    ('square', 1.0, false, 1),
    ('the vip block, text', '2.5', true, 2.5),
    ('none told', null, false, 3),
  ];

  for (final rtl in [false, true]) {
    for (final (name, aspect, block, expected) in shapes) {
      final where = '$name${rtl ? ', right to left' : ''}';

      testWidgets('new podium, $where: the first place draws the plate as height x aspect', (tester) async {
        await pump(tester, RankPodium(top: [_user(1, aspect: aspect, asBlock: block), _user(2, rank: 2), _user(3, rank: 3)]), rtl: rtl);
        expectShape(tester, 20, expected, 'new podium, $where');
        await letGo(tester);
      });

      testWidgets('old podium, $where: the first place draws the plate as height x aspect', (tester) async {
        await pump(
          tester,
          OldItemRankTopThree(
            userTopEntity: _user(1, aspect: aspect, asBlock: block),
            frameImage: '',
            isPhoto: true,
            assetImage: '',
            plate: RankingColors.oldBackgrounds[0],
          ),
          rtl: rtl,
        );
        expectShape(tester, 25, expected, 'old podium, $where');
        await letGo(tester);
      });

      testWidgets('old row, $where: the plate is height x aspect on a 360 frame', (tester) async {
        await pump(tester, OldUserInfoRankWidget(userTopEntity: _user(4, aspect: aspect, asBlock: block, rank: 4), index: 3), rtl: rtl);
        expectShape(tester, 25, expected, 'old row, $where');
        await letGo(tester);
      });
    }
  }

  for (final rtl in [false, true]) {
    for (final aspect in [5.0, 6.0, 9.0]) {
      testWidgets('new podium, aspect $aspect${rtl ? ', right to left' : ''}: the plate is min(height x aspect, the room), never clipped by the row', (tester) async {
        await pump(tester, RankPodium(top: [_user(1, aspect: aspect), _user(2, rank: 2), _user(3, rank: 3)]), rtl: rtl);
        expect(tester.takeException(), isNull);
        final size = tester.getSize(find.byType(VipBadge));
        expect(size.height, closeTo(20, 0.01));
        expect(size.width, closeTo(aspect * 20 > room ? room : aspect * 20, 0.01));
        final row = tester.getRect(find.byWidgetPredicate((w) => w is SizedBox && w.width == 150 && w.height == 20));
        final plate = tester.getRect(find.byType(VipBadge));
        expect(row.inflate(0.5).contains(plate.topLeft) && row.inflate(0.5).contains(plate.bottomRight), isTrue, reason: 'the plate $plate leaves its row $row');
        await letGo(tester);
      });
    }
  }

  for (final bad in <Object>[0, 0.0, -2.0, 'abc', '0']) {
    testWidgets('aspect "$bad" is not a shape: the plate falls back to 3:1', (tester) async {
      expect(rankVipAspect(_user(1, aspect: bad).extras), isNull);
      await pump(tester, RankPodium(top: [_user(1, aspect: bad), _user(2, rank: 2), _user(3, rank: 3)]));
      expectShape(tester, 20, 3, 'new podium with aspect $bad');
      await letGo(tester);
    });
  }
}
