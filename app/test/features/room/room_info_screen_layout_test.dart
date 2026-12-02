import 'package:general/src/features/room/room_strings.dart';
import 'package:general/src/features/groups/groups_strings.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/room_slots.dart';
import 'package:general/src/features/room_medals/room_medals_module.dart';
import 'package:general/src/features/room/room.dart';

/// The room information screen is a card layout - no Owner tab (the
/// owner is a row inside Room), long names and notices shown in full, the
/// medals row always there.
class _NoopUpdateRoom implements UpdateRoomUC {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  setUpAll(() {
    // The medals row is the room medals add-on's seat in the room information
    // screen (slot room.settings_section), not part of the screen itself.
    roomSettingsSections.register(roomMedalsSettingsSection);
    Hive.init(Directory.systemTemp.createTempSync('room_info_layout').path);
    if (!GetIt.I.isRegistered<UpdateRoomBloc>()) {
      GetIt.I.registerFactory<UpdateRoomBloc>(
          () => UpdateRoomBloc(_NoopUpdateRoom()));
    }
  });

  const longIntro =
      'Welcome everyone to the room, please be kind, no spam, and have fun '
      'together - this notice is deliberately long enough to need three lines.';

  Future<void> pump(WidgetTester tester, EnterRoomModel room) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) =>
            MaterialApp(home: SettingScreen(roomData: room)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  EnterRoomModel room() => EnterRoomModel(
        id: 5,
        ownerId: 77,
        roomName: 'A very long room name that used to be cut to a single letter',
        roomDescription: longIntro,
        uidOwnerRoom: '4608519',
        ownerName: 'Owner Name',
      );

  testWidgets('two tabs only: Room and Admins, no Owner tab', (tester) async {
    await pump(tester, room());
    expect(find.byType(Tab), findsNWidgets(2));
    expect(find.widgetWithText(Tab, GroupsStrings.owner.tr()), findsNothing);
    expect(find.widgetWithText(Tab, RoomStrings.room.tr()), findsOneWidget);
  });

  testWidgets('the owner is a row inside the Room tab', (tester) async {
    await pump(tester, room());
    expect(find.byKey(const Key('room_info_owner_name')), findsOneWidget);
    expect(find.text('Owner Name'), findsOneWidget);
  });

  testWidgets('the name and the notice are shown in full', (tester) async {
    final r = room();
    await pump(tester, r);
    expect(find.byKey(const Key('room_info_header_name')), findsOneWidget);
    expect(find.text(r.roomName!), findsNWidgets(2),
        reason: 'header card and the name row');
    expect(find.text(longIntro), findsOneWidget);
  });

  testWidgets('the medals row is always on the screen', (tester) async {
    await pump(tester, room());
    await tester.scrollUntilVisible(
      find.byKey(const Key('room_medals_row')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('room_medals_row')), findsOneWidget);
  });

  testWidgets('the room id is shown once - not repeated in the owner row',
      (tester) async {
    await pump(tester, room());
    expect(find.byType(PublicIdView), findsOneWidget);
  });

  testWidgets('only the owner gets the camera badge on the room picture',
      (tester) async {
    MyDataModel.fromJson(const {'id': 77});
    await pump(tester, room());
    expect(find.byKey(const Key('room_info_cover_edit_badge')), findsOneWidget);
    MyDataModel.fromJson(const {'id': 1});
    await pump(tester, room());
    expect(find.byKey(const Key('room_info_cover_edit_badge')), findsNothing);
  });

  testWidgets('selected tab text is dark, not gold (contrast)', (tester) async {
    await pump(tester, room());
    final bar = tester.widget<TabBar>(find.byType(TabBar));
    expect(bar.labelColor, ColorManager.black);
    expect(bar.indicatorSize, TabBarIndicatorSize.label);
  });
}
