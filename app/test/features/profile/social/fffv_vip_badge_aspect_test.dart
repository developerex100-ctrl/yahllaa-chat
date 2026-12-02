// The VIP plate beside a person in the following / followers / friends / visitors lists is drawn from a height and the shape the server sent
// (`vip_aspect`, width / height): fitted, never stretched into a fixed width. Without a shape the badge draws its own 3:1.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/user_model.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/view/page/f_f_f_screen.dart';
import 'package:general/src/features/vip/presentation/view/components/vip_badge.dart';

const _plate = 'https://example.test/vip.png';

/// A person as the people lists answer: the `vip` block next to the name, `vip_aspect` inside it (or at the top).
UserModel _person({Object? blockAspect, Object? topAspect}) => UserModel.fromJson({
      'id': 7,
      'name': 'Layla',
      'profile': const {'image': ''},
      'vip': {'level': 3, 'vip_img': _plate, if (blockAspect != null) 'vip_aspect': blockAspect},
      if (topAspect != null) 'vip_aspect': topAspect,
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory hiveDir;

  setUpAll(() async {
    hiveDir = Directory.systemTemp.createTempSync('fffv_vip_aspect_hive_');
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
    Places.register(
      'profile.name_look',
      PlaceEntry(id: 'vip', feature: 'vip', data: {
        'read': (extras) {
          final vip = extras.object('vip');
          return vip == null ? null : <String, Object?>{'emblem': '${vip['vip_img']}', 'grade': 3, 'exists': true};
        },
      }),
    );
  });

  Future<Size> plateSize(WidgetTester tester, UserModel user) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(360, 800),
        builder: (_, __) => AppLook(
          builder: (context, l) => MaterialApp(theme: l.theme, home: Scaffold(body: FFFVUserInfoRow(user: user))),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    final size = tester.getSize(find.byType(VipBadge));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
    return size;
  }

  testWidgets('the plate takes the shape the server sent: height x vip_aspect, not a fixed 32', (tester) async {
    final size = await plateSize(tester, _person(blockAspect: 2.0));
    expect(size.height, closeTo(15.h, 0.01));
    expect(size.width, closeTo(15.h * 2.0, 0.01));
  });

  testWidgets('a shape at the top of the row, or sent as text, is read too', (tester) async {
    expect((await plateSize(tester, _person(topAspect: 4.0))).width, closeTo(15.h * 4.0, 0.01));
    expect((await plateSize(tester, _person(blockAspect: '1.5'))).width, closeTo(15.h * 1.5, 0.01));
  });

  testWidgets('without a shape (or a bad one) the badge draws its own 3:1', (tester) async {
    for (final bad in <Object?>[null, 0, -2, 'x']) {
      final size = await plateSize(tester, _person(blockAspect: bad));
      expect(size.width / size.height, closeTo(VipBadge.fallbackAspect, 0.01), reason: 'aspect $bad');
    }
  });
}
