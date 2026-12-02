import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/room/room_assets.dart';
import 'package:general/src/features/room/presentation/component/buttons/microphone_button.dart';
import 'package:general/src/features/room/room_controls_looks.dart';
import 'package:general/src/features/room_pk/room_pk_config.dart';
import 'package:general/src/features/room_pk/room_pk_places.dart';

// The room's controls are drawn as pictures when the look picture_icons is chosen for voice_rooms.controls; none, classic or an unknown look is the
// classic buttons. The old switch (the old icon_controls token) is no longer read by the rooms, the emoji or the PK add-on.
void main() {
  setUp(() {
    Look.reset();
    lookRegistry.clear();
    registerRoomControlsLooks();
  });
  tearDown(() {
    Look.reset();
    lookRegistry.clear();
  });

  bool chosen(String? look) {
    Look.apply({if (look != null) 'voice_rooms.controls': look});
    return roomPictureIcons;
  }

  test('the point and the id are the text the server declares', () {
    expect(roomsControlsPoint, 'voice_rooms.controls');
    expect(roomsControlsPictureIcons, 'picture_icons');
  });

  test('picture_icons is chosen only by its own id', () {
    expect(chosen('picture_icons'), isTrue);
    expect(chosen('classic'), isFalse);
    expect(chosen(null), isFalse);
    expect(chosen('zz_unknown'), isFalse);
    expect(lookRegistry.all.where((e) => e.point == 'voice_rooms.controls').map((e) => e.look).toSet(), {'picture_icons'});
  });

  testWidgets('RoomControlsLooked draws again when the look changes', (tester) async {
    await tester.pumpWidget(MaterialApp(home: RoomControlsLooked(builder: (_, pictures) => Text(pictures ? 'pictures' : 'classic'))));
    expect(find.text('classic'), findsOneWidget);
    Look.apply({'voice_rooms.controls': 'picture_icons'});
    await tester.pump();
    expect(find.text('pictures'), findsOneWidget);
    Look.apply({});
    await tester.pump();
    expect(find.text('classic'), findsOneWidget);
  });

  testWidgets('the PK card of the mode selector is hidden by the picture-icons look and shown by the classic one', (tester) async {
    pkRoomEnabled.value = true;
    addTearDown(() => pkRoomEnabled.value = false);
    Widget? built;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) {
        built = roomPkModeCard.builder(context, RoomModeCardContext(roomId: '1', closeSheet: () {}));
        return const SizedBox();
      }),
    ));
    expect(built, isNotNull);
    Look.apply({'voice_rooms.controls': 'picture_icons'});
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) {
        built = roomPkModeCard.builder(context, RoomModeCardContext(roomId: '1', closeSheet: () {}));
        return const SizedBox();
      }),
    ));
    expect(built, isNull);
  });

  group('the mic button (no engine yet: the static muted icon)', () {
    Future<void> pump(WidgetTester tester) async {
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => const MaterialApp(home: Scaffold(body: Center(child: MicrophoneButton()))),
      ));
      await tester.pump();
    }

    Finder asset(String name) => find.byWidgetPredicate((w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == name);

    testWidgets('picture_icons chosen: the picture of the muted mic, no circle icon', (tester) async {
      Look.apply({'voice_rooms.controls': 'picture_icons'});
      await pump(tester);
      expect(asset(RoomAssets.micOffIcon), findsOneWidget);
      expect(find.byIcon(Icons.mic_off), findsNothing);
    });

    testWidgets('not chosen: the classic circle with the mic_off icon, no picture', (tester) async {
      await pump(tester);
      expect(find.byIcon(Icons.mic_off), findsOneWidget);
      expect(asset(RoomAssets.micOffIcon), findsNothing);
    });

    testWidgets('the button follows a change of the look while it is on screen', (tester) async {
      await pump(tester);
      expect(find.byIcon(Icons.mic_off), findsOneWidget);
      Look.apply({'voice_rooms.controls': 'picture_icons'});
      await tester.pump();
      expect(asset(RoomAssets.micOffIcon), findsOneWidget);
    });
  });

  test('no widget of the rooms, the emoji or the PK add-on reads the old switch', () {
    for (final dir in ['lib/src/features/room', 'lib/src/features/room_emoji', 'lib/src/features/room_pk']) {
      for (final f in Directory(dir).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        expect(f.readAsStringSync().contains("flag('icon_controls')"), isFalse, reason: f.path);
      }
    }
  });
}
