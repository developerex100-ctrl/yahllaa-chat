// The classic card's top row (the flag, the owner's avatar and the agency chip) holds in a narrow card: no overflow at 150 and at 120 wide.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/features/profile/personal_data/country_places.dart';
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/domain/entities/room_parts_entity.dart';
import 'package:general/src/features/room/presentation/home_rooms/view/new_room_card_widget.dart';
import 'package:general/src/features/room/room_card_looks.dart';
import 'package:hive/hive.dart';


const _room = RoomEntity(
  id: 1,
  roomId: 'r-1',
  name: 'Midnight Poets Society Lounge',
  visitorsCount: 42,
  cover: '',
  roomDescription: 'come and talk',
  country: CountryRoomEntity(id: 64, name: 'Egypt', flag: '', phoneCode: '20', lang: 'ar', iso: 'EG'),
  agency: AgencyEntity(id: 3, name: 'Falcon Agency With A Long Name'),
  passwordStatus: true,
  isPK: true,
  badges: {'lucky_box'},
  streamType: 'audio',
  ownerName: 'Mona',
  ownerImage: '',
  roomLevelImage: '',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late String previousPath;

  setUpAll(() {
    registerUserCountryPlaces();
    tmp = Directory.systemTemp.createTempSync('appgo_room_card_narrow');
    Hive.init(tmp.path);
    previousPath = EndPoints.androidPath;
    EndPoints.androidPath = tmp.path;
  });

  tearDownAll(() async {
    EndPoints.androidPath = previousPath;
    await Hive.close();
  });

  setUp(() {
    // the visitors flame asks the visibility detector; with no interval it leaves no timer open at the end of a test
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    lookRegistry.clear();
    registerRoomCardLooks();
    AppThemeMode.setForTest(ThemeChoice.light);
  });

  tearDown(() {
    AppThemeMode.setForTest(null);
    Look.reset();
    lookRegistry.clear();
  });

  for (final width in [180.0, 150.0, 120.0, 100.0, 90.0]) {
    for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
      testWidgets('the classic card at $width wide draws without overflowing: ${dir.name}', (tester) async {
        final overflows = <String>[];
        final others = <String>[];
        final previous = FlutterError.onError;
        FlutterError.onError = (details) {
          final text = details.exceptionAsString();
          (text.contains('overflowed') ? overflows : others).add(text.split('\n').first);
        };
        addTearDown(() => FlutterError.onError = previous);
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(400, 900),
          builder: (_, __) => MaterialApp(
            home: Directionality(
              textDirection: dir,
              child: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(width: width, height: width * 4 / 3, child: NewRoomCardWidget(roomEntity: _room, isShowSVGA: false)),
                ),
              ),
            ),
          ),
        ));
        await tester.pump();

        FlutterError.onError = previous;
        expect(others, isEmpty, reason: 'something other than an overflow went wrong');
        expect(overflows, isEmpty);
      });
    }
  }
}
