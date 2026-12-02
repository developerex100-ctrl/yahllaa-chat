import '../../support/translation_files.dart';
import 'package:general/src/core/base/user_fields.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:general/src/features/games/games_strings.dart';
import 'package:general/src/features/room/room_strings.dart';
import 'package:general/src/features/lucky_box/lucky_box_strings.dart';

// ignore: implementation_imports
import 'package:easy_localization/src/localization.dart';
// ignore: implementation_imports
import 'package:easy_localization/src/translations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/core/entities/my_data_entity.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/room/presentation/component/buttons/basic_tool/basic_tool_dialog.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room/engine/room_admin_permissions.dart';
import 'package:general/src/features/room/engine/room_session.dart';

/// THE ROOM TOOLS SHEET, AS THE OWNER SEES IT.
///
/// #22 — the games tile vanished whenever the speaker tile was the first cell.
/// The grid reserved one extra cell (games) but, with the speaker in front, it
/// needed two, so the index games lived at was never built. The owner is on
/// exactly that theme. Games and the lucky box are no longer the room's own
/// tiles: they reach the sheet through the neutral `roomTools` place, so the
/// test fills it with two stand-in sheet tools and checks every one is built.
///
/// #23 — «قفل/فتح التعليقات» did not flip when tapped. The tile listened to the
/// comments flag only when its TRANSLATED title contained the English key
/// "Comments" (never true in Arabic), and even when it listened it re-rendered
/// the title computed when the sheet was built.

class _UserBloc extends Cubit<FetchUserDataState> implements FetchUserDataBloc {
  _UserBloc(bool games)
      : super(FetchUserDataState(
          userEntity: MyDataEntity(extras: UserExtras({'game_available': games})),
        ));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _OnRoomBloc extends Fake implements OnRoomBloc {
  final List<Object> events = [];
  @override
  void add(Object? event) => events.add(event!);
}

void _loadLanguage(String code) {
  final map = code == 'en'
      ? <String, dynamic>{}
      : translationsOf('$code')
          as Map<String, dynamic>;
  Localization.load(Locale(code), translations: Translations(map));
}

Future<void> _pumpSheet(
  WidgetTester tester, {
  required bool isAdmin,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: BasicToolDialog(
              roomData: EnterRoomModel(id: 4021, ownerId: 7),
              ownerId: '7',
              userId: '42',
              isOnMic: false,
              isAdmin: isAdmin,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}


/// The session the sheet reads: owner 7 and one admin (42) holding [powers] (null: all, a legacy admin).
void _adminOf(int id, List<String>? powers) {
  RoomSession.instance.reset();
  RoomSession.instance.room = EnterRoomModel(id: 4021, ownerId: 7, admins: ['$id'], adminPermissions: {'$id': powers});
  RoomSession.instance.adminsInRoom['$id'] = '$id';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _OnRoomBloc onRoom;

  setUp(() {
    _loadLanguage('en');
    RoomData.instance.isCommentsClosed.value = false;
    di.registerSingleton<RoomStateManager>(RoomStateManager());
    di.registerSingleton<FetchUserDataBloc>(_UserBloc(true));
    onRoom = _OnRoomBloc();
    di.registerSingleton<OnRoomBloc>(onRoom);
    for (final (id, title) in [
      ('games_sheet', GamesStrings.games),
      ('lucky_box_sheet', LuckyBoxStrings.luckyBox),
    ]) {
      roomTools.register(RoomTool(
        id: id,
        order: 1000,
        placement: RoomToolPlacement.sheet,
        builder: (_, __) => Text(title.tr()),
      ));
    }
  });

  tearDown(() async {
    RoomSession.instance.reset();
    roomTools.clear();
    RoomStateManager().stateNotifier.value = RoomStateType.none;
    RoomData.instance.isCommentsClosed.value = false;
    await di.reset();
  });

  group('#22 the games tile', () {
    testWidgets('shows when the speaker tile leads the grid', (tester) async {
      RoomStateManager().stateNotifier.value = RoomStateType.audioActive;
      await _pumpSheet(tester, isAdmin: false);

      expect(find.byType(SpeakerButton), findsOneWidget);
      expect(find.text(GamesStrings.games.tr()), findsOneWidget);
    });

    testWidgets('shows when there is no speaker tile', (tester) async {
      RoomStateManager().stateNotifier.value = RoomStateType.videoActive;
      await _pumpSheet(tester, isAdmin: false);

      expect(find.byType(SpeakerButton), findsNothing);
      expect(find.text(GamesStrings.games.tr()), findsOneWidget);
    });

    testWidgets('every tool still shows next to the speaker', (tester) async {
      RoomStateManager().stateNotifier.value = RoomStateType.audioActive;
      await _pumpSheet(tester, isAdmin: false);

      // Non-owner, non-admin: the other features' tiles and effect are visible.
      expect(find.text(LuckyBoxStrings.luckyBox.tr()), findsOneWidget);
      expect(find.text(RoomStrings.effect.tr()), findsOneWidget);
    });
  });

  group('a tool the viewer does not have leaves no empty cell (owner 11-27)', () {
    testWidgets('the grid counts only the tools that are there: one more hidden tool changes nothing', (tester) async {
      RoomStateManager().stateNotifier.value = RoomStateType.videoActive;
      await _pumpSheet(tester, isAdmin: false);
      final before = (tester.widget<GridView>(find.byType(GridView)).childrenDelegate as SliverChildBuilderDelegate).estimatedChildCount;
      await tester.pumpWidget(const SizedBox());

      roomTools.register(RoomTool(id: 'hidden_one', order: 1001, placement: RoomToolPlacement.sheet, visibleWhen: (_, __) => false, builder: (_, __) => const SizedBox.shrink()));
      await _pumpSheet(tester, isAdmin: false);
      final after = (tester.widget<GridView>(find.byType(GridView)).childrenDelegate as SliverChildBuilderDelegate).estimatedChildCount;

      expect(after, before, reason: 'a hidden tool takes no cell');
    });
  });

  group('what a room admin sees in the tools sheet is what his powers allow (owner 11-27)', () {
    final lockTile = RoomStrings.lockComments;
    testWidgets('an admin with only the music power sees lock comments (any admin) but not clear comments, the banned, nor the admins tools', (tester) async {
      RoomStateManager().stateNotifier.value = RoomStateType.audioActive;
      _adminOf(42, ['music']);
      await _pumpSheet(tester, isAdmin: true);

      expect(find.text(lockTile.tr()), findsOneWidget, reason: "locking the comments is any admin's (owner 11-27)");
      expect(find.text(RoomStrings.cleanComments.tr()), findsNothing);
      expect(find.text(RoomStrings.bannedUsers.tr()), findsNothing);
      expect(find.text(RoomStrings.adminsTool.tr()), findsNothing);
    });

    testWidgets('with manage_chat and ban_users he sees the comments and the banned, never the admins', (tester) async {
      RoomStateManager().stateNotifier.value = RoomStateType.audioActive;
      _adminOf(42, ['manage_chat', 'ban_users']);
      await _pumpSheet(tester, isAdmin: true);

      expect(find.text(lockTile.tr()), findsOneWidget);
      expect(find.text(RoomStrings.cleanComments.tr()), findsOneWidget);
      expect(find.text(RoomStrings.bannedUsers.tr()), findsOneWidget);
      expect(find.text(RoomStrings.adminsTool.tr()), findsNothing);
    });

    testWidgets('the owner sees the admins tool', (tester) async {
      RoomStateManager().stateNotifier.value = RoomStateType.audioActive;
      _adminOf(42, ['music']);
      await tester.binding.setSurfaceSize(null);
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: BasicToolDialog(roomData: EnterRoomModel(id: 4021, ownerId: 7), ownerId: '7', userId: '7', isOnMic: false, isAdmin: false),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text(RoomStrings.adminsTool.tr()), findsOneWidget);
    });

    testWidgets('the tool is called Room background', (tester) async {
      expect(RoomStrings.roomBackground, 'Room background');
    });
  });

  group('#23 lock / unlock comments flips on tap', () {
    for (final lang in ['ar', 'en']) {
      testWidgets('in $lang', (tester) async {
        _loadLanguage(lang);
        RoomStateManager().stateNotifier.value = RoomStateType.audioActive;
        _adminOf(42, ['manage_chat']);
        await _pumpSheet(tester, isAdmin: true);

        final lock = RoomStrings.lockComments.tr();
        final unlock = RoomStrings.unlockComments.tr();
        expect(lock, isNot(unlock));

        expect(find.text(lock), findsOneWidget);
        await tester.tap(find.text(lock));
        await tester.pump();

        expect(RoomData.instance.isCommentsClosed.value, isTrue);
        expect(onRoom.events.single, isA<LockCommentsEvent>());
        expect(find.text(unlock), findsOneWidget);
        expect(find.text(lock), findsNothing);

        await tester.tap(find.text(unlock));
        await tester.pump();

        expect(RoomData.instance.isCommentsClosed.value, isFalse);
        expect(onRoom.events.last, isA<UnLockCommentsEvent>());
        expect(find.text(lock), findsOneWidget);
      });
    }
  });
}
