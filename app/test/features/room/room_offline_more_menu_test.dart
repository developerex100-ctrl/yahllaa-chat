import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/component/buttons/basic_tool/basic_tool_dialog.dart';
import 'package:general/src/features/room/presentation/engine_state/room_offline_bottom_bar.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:general/src/features/music/music_room_places.dart';
import 'package:general/src/features/music/music_strings.dart';
import 'package:general/src/features/room/presentation/banned_users/view/banned_users_page.dart';
import 'package:general/src/features/room/room_strings.dart';

/// Owner 2026-11-13 (appgo-test, no stream keys): the three dots in the room's bar answered "this needs the audio connection". What do the three
/// dots have to do with the connection? They open the tools sheet; only the tools that really need the engine (mic mode, music) say it, inside it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AppToast.resetForTest();
    di.registerSingleton<RoomStateManager>(RoomStateManager());
    RoomData.instance.room = EnterRoomModel(id: 4021, ownerId: MyDataModel.getInstance().id);
    // the music tool as the music feature registers it: a test that holds a stand-in would not notice the flag leaving the real one
    roomTools.register(musicRoomTool);
  });

  tearDown(() async {
    roomTools.clear();
    await di.reset();
  });

  Future<void> pumpBar(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 2000 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 2000),
      builder: (_, __) => const MaterialApp(home: Scaffold(body: Align(alignment: Alignment.bottomCenter, child: RoomOfflineBottomBar()))),
    ));
    await tester.pump();
  }

  testWidgets('the three dots open the tools sheet with the engine down, with no message', (tester) async {
    await pumpBar(tester);
    await tester.tap(find.byKey(const ValueKey('room_offline_more_button')));
    await tester.pumpAndSettle();

    expect(find.byType(BasicToolDialog), findsOneWidget);
    expect(find.text(RoomStrings.engineNeedsConnection.tr()), findsNothing);
    expect(find.text(RoomStrings.basicTools.tr()), findsOneWidget);
  });

  testWidgets('a tool with no audio in it works as usual, and the ones that need the engine say so inside the sheet', (tester) async {
    await pumpBar(tester);
    await tester.tap(find.byKey(const ValueKey('room_offline_more_button')));
    await tester.pumpAndSettle();

    expect(find.text(RoomStrings.effect.tr()), findsOneWidget, reason: 'the effects tool has no audio in it');
    expect(find.text(RoomStrings.engineNeedsConnection.tr()), findsNothing);

    expect(musicRoomTool.needsEngine, isTrue);
    await tester.tap(find.text(MusicStrings.music.tr()), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(RoomStrings.engineNeedsConnection.tr()), findsOneWidget, reason: 'the real music tool says it needs the engine (and opens nothing: its bloc is not even registered here)');
    await tester.pump(const Duration(seconds: 5));
    AppToast.resetForTest();

    await tester.tap(find.text(RoomStrings.micMode.tr()));
    await tester.pump();
    expect(find.text(RoomStrings.engineNeedsConnection.tr()), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    AppToast.resetForTest();

    // the banned users page reads the engine's controller: with the engine down it would only show its error
    await tester.tap(find.text(RoomStrings.bannedUsers.tr()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(RoomStrings.engineNeedsConnection.tr()), findsOneWidget);
    expect(find.byType(BannedUsersPage), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  group('the speaker tile in an audio room', () {
    Future<void> sheet(WidgetTester tester, {required bool engineOffline}) async {
      RoomStateManager().stateNotifier.value = RoomStateType.audioActive;
      addTearDown(() => RoomStateManager().stateNotifier.value = RoomStateType.none);
      tester.view.physicalSize = const Size(390 * 3, 2000 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 2000),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: BasicToolDialog(
              roomData: RoomData.instance.room,
              ownerId: '7',
              userId: '7',
              isOnMic: false,
              isAdmin: false,
              engineOffline: engineOffline,
            ),
          ),
        ),
      ));
      await tester.pump();
    }

    testWidgets('is drawn with the engine up (the control)', (tester) async {
      await sheet(tester, engineOffline: false);
      expect(find.byType(SpeakerButton), findsOneWidget);
    });

    testWidgets('is left out with the engine down: it has no speaker to switch', (tester) async {
      await sheet(tester, engineOffline: true);
      expect(find.byType(SpeakerButton), findsNothing);
    });
  });

  testWidgets('the sound-off button of the bar still says it needs the connection', (tester) async {
    await pumpBar(tester);
    await tester.tap(find.byIcon(Icons.volume_off_rounded));
    await tester.pump();

    expect(find.text(RoomStrings.engineNeedsConnection.tr()), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });
}
