import '../../support/translation_files.dart';
// ignore: implementation_imports
import 'package:easy_localization/src/localization.dart';
// ignore: implementation_imports
import 'package:easy_localization/src/translations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/entities/my_data_entity.dart';
import 'package:general/src/core/base/user_fields.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/room/engine/room_session.dart';
import 'package:general/src/features/room/presentation/component/buttons/basic_tool/basic_tool_dialog.dart';
import 'package:general/src/features/room/room.dart';
import 'package:general/src/features/room/room_boxes_tool.dart';
import 'package:general/src/features/room/room_module.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:general/src/features/room/room_strings.dart';

/// Owner decision 2026-12-01: the box shows inside the room. The audio room's tools sheet gets its tile through the neutral `roomTools` place;
/// this draws the real sheet and looks for the tile.
class _UserBloc extends Cubit<FetchUserDataState> implements FetchUserDataBloc {
  _UserBloc() : super(FetchUserDataState(userEntity: MyDataEntity(extras: UserExtras({'game_available': false}))));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _OnRoomBloc extends Fake implements OnRoomBloc {
  @override
  void add(Object? event) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Localization.load(const Locale('en'), translations: Translations(<String, dynamic>{}));
    di.registerSingleton<RoomStateManager>(RoomStateManager());
    di.registerSingleton<FetchUserDataBloc>(_UserBloc());
    di.registerSingleton<OnRoomBloc>(_OnRoomBloc());
  });
  tearDown(() async {
    RoomSession.instance.reset();
    roomTools.clear();
    await di.reset();
  });

  Future<List<RouteSettings>> pumpSheet(WidgetTester tester) async {
    final pushed = <RouteSettings>[];
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          onGenerateRoute: (s) {
            pushed.add(s);
            return MaterialPageRoute<void>(settings: s, builder: (_) => const Scaffold(body: Text('hall')));
          },
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: BasicToolDialog(roomData: EnterRoomModel(id: 4021, ownerId: 7), ownerId: '7', userId: '42', isOnMic: false, isAdmin: false),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return pushed;
  }

  testWidgets('the audio room tools sheet shows the boxes tile', (tester) async {
    registerRoomBoxesTool();
    await pumpSheet(tester);

    expect(find.byKey(const ValueKey('room_boxes_tile')), findsOneWidget);
    expect(find.text(RoomStrings.luckyBox.tr()), findsOneWidget);
  });

  testWidgets('the tile opens the box page with the room id', (tester) async {
    registerRoomBoxesTool();
    final pushed = await pumpSheet(tester);

    await tester.tap(find.byKey(const ValueKey('room_boxes_tile')));
    await tester.pumpAndSettle();

    final hall = pushed.lastWhere((r) => r.name == RoomBoxesRoutes.hall);
    expect(hall.arguments, {RoomBoxesRoutes.venueArgument: '4021'});
  });

  testWidgets('nothing registered: no tile', (tester) async {
    await pumpSheet(tester);

    expect(find.byKey(const ValueKey('room_boxes_tile')), findsNothing);
  });

  test('the tile is the lucky box feature\'s: it follows that switch', () {
    expect(roomBoxesTool.feature, 'lucky_box');
    expect(roomBoxesTool.placement, RoomToolPlacement.sheet);
  });

  test('the room module registers the boxes tile', () {
    RoomModule().registerDependencies(GetIt.asNewInstance());

    expect(roomTools.all.map((t) => t.id), contains('room_boxes'));
  });
}
