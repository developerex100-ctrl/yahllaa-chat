import 'package:general/src/features/room/room_routes.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/engine/room_share_dialog.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/routes/routes.dart';

/// app#360 card 4: the share sheet both rooms and the live stream open lives in
/// room_core and names no home feature; the friends screen warms its own list.
void main() {
  tearDown(Places.clear);

  testWidgets('"send to friends" opens the friends screen with the room',
      (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    Places.register('share.send', const PlaceEntry(id: 'chats'));
    RouteSettings? opened;
    final room = EnterRoomModel(id: 5, ownerId: 6);
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        onGenerateRoute: (s) {
          if (s.name == '/') {
            return MaterialPageRoute(
              settings: s,
              builder: (_) => Scaffold(body: RoomShareDialog(roomEntity: room)),
            );
          }
          opened = s;
          return MaterialPageRoute(
              settings: s, builder: (_) => const SizedBox(key: Key('friends')));
        },
      ),
    ));

    await t.tap(find.byType(InkWell).first);
    await t.pumpAndSettle();

    expect(opened?.name, RoomRoutes.shareRoomScreenInternal);
    expect(identical(opened?.arguments, room), isTrue);
    expect(find.byKey(const Key('friends')), findsOneWidget);
  });

  testWidgets('without the chats feature there is no friends entry', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    Places.clear();
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: RoomShareDialog(roomEntity: EnterRoomModel(id: 5, ownerId: 6)),
        ),
      ),
    ));

    expect(find.byType(RoomShareDialog), findsOneWidget);
    var taps = 0;
    for (final i in t.widgetList<InkWell>(find.byType(InkWell))) {
      if (i.onTap != null) taps++;
    }
    // only the system-share entry is left
    expect(taps, 1);
  });

  test('the dialog names no feature and the friends screen warms its list', () {
    final dialog = File('lib/src/features/room/engine/room_share_dialog.dart')
        .readAsStringSync();
    expect(RegExp('src/features/(?!room/)').hasMatch(dialog), isFalse);
    final liveDialog = File('lib/src/features/live/engine/live_share_dialog.dart')
        .readAsStringSync();
    expect(RegExp('src/features/(?!live/)').hasMatch(liveDialog), isFalse);
    final screen = File(
            'lib/src/features/room/presentation/share/share_room_internal_screen.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    final init = screen.substring(
        screen.indexOf('void initState()'), screen.indexOf('super.initState()'));
    expect(init.contains('di<SearchBloc>().add('), isTrue);
    expect(init.contains("scope: 'user-friends'"), isTrue);
    expect(init.contains("keyWord: ' '"), isTrue);
  });
}
