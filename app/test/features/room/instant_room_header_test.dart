// The room's header is up from the first frame with what the card said: the name, the cover and the count of people, before the room has
// connected (before the card's layer is taken away by bodyReady). At 360 wide, both directions, no overflow.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/presentation/component/room_header/room_header.dart';
import 'package:general/src/features/room/presentation/component/room_header/number_of_visitor/number_visitor.dart';
import 'package:general/src/features/room/presentation/component/room_header/number_of_visitor/visitors_room_screen/visitors_room_screen.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:get_it/get_it.dart';

void main() {
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('instant_room_header_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() async {
    await GetIt.instance.reset();
    GetIt.instance.registerFactory<RoomStateManager>(() => RoomStateManager());
  });

  tearDown(() => GetIt.instance.reset());

  void cardOf({required int count}) {
    RoomData.instance.room = EnterRoomModel(id: 5, ownerId: 9, roomName: 'Dream room', roomCover: 'cover.png');
    RoomData.instance.cardVisitors = (roomId: 5, count: count, images: const <String>['a.png', 'b.png']);
  }

  for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
    testWidgets('the header shows the card name, cover and count before any connect, 360 wide ($dir)', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      cardOf(count: 42);

      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(360, 740),
        builder: (_, __) => MaterialApp(
          builder: (context, child) => Directionality(textDirection: dir, child: child!),
          home: const Scaffold(body: RoomHeader()),
        ),
      ));
      await tester.pump();

      expect(find.text('Dream room'), findsOneWidget);
      expect(find.byType(EntityImage), findsOneWidget);
      expect(find.text('+36'), findsOneWidget, reason: 'the card count (42 people, 6 faces), nobody is listed yet');
      expect(tester.takeException(), isNull);
    });
  }

  visitorStripTests(cardOf);

  testWidgets('the card count is for its own room only', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    cardOf(count: 42);
    RoomData.instance.cardVisitors = (roomId: 77, count: 42, images: const <String>[]);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(360, 740),
      builder: (_, __) => const MaterialApp(home: Scaffold(body: RoomHeader())),
    ));
    await tester.pump();
    expect(find.text('+36'), findsNothing);
  });
}

class _Controller extends Fake implements UTDRoomController {
  final people = StreamController<List<UTDParticipant>>.broadcast();
  List<UTDParticipant> now = const [];

  @override
  List<UTDParticipant> get participants => now;

  @override
  Stream<List<UTDParticipant>> get participantsStream => people.stream;
}

void visitorStripTests(void Function({required int count}) cardOf) {
  Widget host(Widget child) => ScreenUtilInit(
        designSize: const Size(360, 740),
        builder: (_, __) => MaterialApp(home: Scaffold(body: Center(child: child))),
      );

  EnterRoomModel room() => EnterRoomModel(id: 5, ownerId: 9, roomName: 'Dream');

  testWidgets('the strip with the card faces opens a sheet with those faces and the count on tap', (tester) async {
    await tester.pumpWidget(host(NumberOfVisitor(
      ownerId: '9',
      vistors: [UTDParticipant(id: 'card_0', name: '', attributes: const {'avatar': 'a.png'})],
      myDataModel: MyDataModel.getInstance(),
      roomData: room(),
      cardCount: 42,
    )));
    await tester.tap(find.byType(NumberOfVisitor));
    await tester.pump();
    expect(find.byKey(const ValueKey('card_visitors_sheet')), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
  });

  testWidgets('the strip with a count but no faces ignores the tap', (tester) async {
    await tester.pumpWidget(host(NumberOfVisitor(
      ownerId: '9',
      vistors: const [],
      myDataModel: MyDataModel.getInstance(),
      roomData: room(),
      cardCount: 42,
    )));
    await tester.tap(find.byType(NumberOfVisitor));
    await tester.pump();
    expect(find.byKey(const ValueKey('card_visitors_sheet')), findsNothing);
    expect(find.byType(VisitorsRoomScreen), findsNothing);
  });

  testWidgets('the header goes from the card to the real list: the card disappears, the strip keeps its place and size', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = _Controller();
    addTearDown(controller.people.close);
    cardOf(count: 42);
    RoomData.instance.utdController = controller;
    addTearDown(() => RoomData.instance.utdController = null);

    await tester.pumpWidget(host(const RoomHeader()));
    await tester.pump();
    expect(find.text('+36'), findsOneWidget);
    final before = tester.getRect(find.byType(NumberOfVisitor));

    controller.now = [for (var i = 0; i < 3; i++) UTDParticipant(id: '${i + 1}', name: '', attributes: const {'avatar': 'x.png'})];
    controller.people.add(controller.now);
    await tester.pump();
    await tester.pump();

    expect(find.text('+36'), findsNothing, reason: 'the room listed its own people: the card is gone');
    expect(find.text('3'), findsOneWidget);
    final after = tester.getRect(find.byType(NumberOfVisitor));
    expect(after.right, before.right, reason: 'the strip stays on its edge');
    expect(after.top, before.top);
    expect(after.height, before.height);
  });
}
