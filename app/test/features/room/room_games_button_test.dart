// The games button of the room's bottom bar: it exists only while something fills `games.picker` and answers `available`; the bar adds neither the
// button nor its gap otherwise, and builds again when the answer changes while the room is open. A tap asks the place with the tapped context.
// The room never names the games feature: the tests fill the place with a stand-in.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show MyDataModel, RequestState;
import 'package:general/src/core/ui/app_feature_icon.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/room/api.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/presentation/component/buttom_bar/buttom_bar_widget.dart';
import 'package:general/src/features/room/presentation/room_controller.dart';
import 'package:general/src/features/room/room_assets.dart';
import 'package:general/src/features/room/room_controls_looks.dart';
import 'package:general/src/features/room/room_games_button.dart';
import 'package:general/src/features/room/room_module.dart';
import 'package:general/src/features/room/room_scene.dart';
import 'package:get_it/get_it.dart';

const _viewer = RoomBarContext(isOwner: false, isOnSeat: false);

bool _available = true;
final _asked = <BuildContext>[];

PlaceEntry _picker() => PlaceEntry(id: 'games_picker_stub', data: {
      'available': () => _available,
      'call': (Map<String, Object?> args) async {
        _asked.add(args['context']! as BuildContext);
        return <String, Object?>{'opened': true};
      },
    });

class _A implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _B implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// The real user-data bloc (the one the button follows), with a way to make it say something changed.
class _UserBloc extends FetchUserDataBloc {
  _UserBloc() : super(_A(), _B());

  int n = 0;

  // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
  void changed() => emit(state.copyWith(message: "change ${++n}"));
}

Widget _host(Widget child, {TextDirection dir = TextDirection.ltr}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: dir,
        child: ScreenUtilInit(
          designSize: const Size(360, 800),
          builder: (_, __) => Scaffold(body: Center(child: child)),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Places.clear();
    _available = true;
    _asked.clear();
    roomBarButtonSlot.clear();
    roomTools.clear();
    Look.reset();
    lookRegistry.clear();
    registerRoomControlsLooks();
    MyDataModel.fromJson({'id': 9, 'name': 'me'});
    RoomData.instance.room = EnterRoomModel(id: 7, ownerId: 9);
    roomTools.register(RoomTool(
      id: 'gift',
      order: 1,
      placement: RoomToolPlacement.bottomBar,
      builder: (c, s) => const SizedBox(key: Key('gift-tool'), width: 30, height: 30),
    ));
  });

  tearDown(() async {
    Places.clear();
    roomBarButtonSlot.clear();
    roomTools.clear();
    Look.reset();
    lookRegistry.clear();
    const MyDataModel().clearInstance();
    await GetIt.instance.reset();
  });

  test('the room module registers the button: from an empty registry, in both layouts, under the voice rooms feature', () {
    expect(roomBarButtonSlot.all, isEmpty);
    RoomModule().registerDependencies(GetIt.asNewInstance());
    final e = roomBarButtonSlot.visible().where((s) => s.id == 'room_games').toList();
    expect(e, hasLength(1));
    expect(e.single.feature, 'voice_rooms');
    expect(e.single.builder.newLook, RoomBarAnchor.actions);
    expect(e.single.builder.defaultLook, RoomBarAnchor.afterMic);
    expect(e.single.builder.rebuildOn, isNotNull);
  });

  testWidgets('the builder: a widget while the place is filled and available, null when it is empty or says no', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(_host(Builder(builder: (c) {
      context = c;
      return const SizedBox();
    })));
    Widget? built() => roomGamesBarButton.builder.build(context, _viewer);

    expect(built(), isNull, reason: 'nobody fills games.picker');
    Places.register(roomGamesPickerPlace, _picker());
    expect(built(), isA<RoomGamesButton>());
    _available = false;
    expect(built(), isNull, reason: 'the place is filled but the user may not play');
    _available = true;
    expect(built(), isA<RoomGamesButton>());
  });

  testWidgets('a tap calls games.picker with the context of the button', (tester) async {
    Places.register(roomGamesPickerPlace, _picker());
    await tester.pumpWidget(_host(const RoomGamesButton()));
    await tester.tap(find.byType(RoomGamesButton));
    await tester.pump();
    expect(_asked, hasLength(1));
    expect(_asked.single.mounted, isTrue);
  });

  testWidgets('the name is the key voice_rooms.games.title and the picture is the panel key voice_rooms.bar.games over the room file', (tester) async {
    await tester.pumpWidget(_host(const RoomGamesButton()));
    final icon = tester.widget<AppFeatureIcon>(find.byType(AppFeatureIcon));
    expect(icon.iconKey, 'voice_rooms.bar.games');
    expect(icon.fallbackAsset, RoomAssets.gamesBar);
    expect(roomGamesTitleKey, 'voice_rooms.games.title');
    final semantics = tester.widget<Semantics>(find.descendant(of: find.byType(RoomGamesButton), matching: find.byType(Semantics)).first);
    expect(semantics.properties.label, roomGamesTitleKey, reason: 'with no translation loaded the key itself is what .tr() answers');
    expect(semantics.properties.button, isTrue);
  });

  group('the real bottom bar', () {
    Future<void> bar(WidgetTester t) => t.pumpWidget(ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => const MaterialApp(home: Scaffold(body: ButtomBarWidget())),
        ));

    double giftX(WidgetTester t) => t.getTopLeft(find.byKey(const Key('gift-tool'))).dx;

    for (final look in ['classic', 'picture_icons']) {
      testWidgets('$look layout: no button and no gap while it is not available; the button and its place while it is', (t) async {
        Look.apply({'voice_rooms.controls': look});
        final bloc = _UserBloc();
        GetIt.instance.registerSingleton<FetchUserDataBloc>(bloc);
        roomBarButtonSlot.register(roomGamesBarButton);

        // no place filled: the bar as it is without the button
        await bar(t);
        final without = giftX(t);
        expect(find.byType(RoomGamesButton), findsNothing);

        // filled but the user may not play: the same bar, to the pixel (a button that draws nothing still took a gap)
        _available = false;
        Places.register(roomGamesPickerPlace, _picker());
        bloc.changed();
        await t.idle();
        await t.pump();
        expect(find.byType(RoomGamesButton), findsNothing);
        expect(giftX(t), without, reason: '$look: the unavailable button leaves nothing behind');

        // the session says the user may play now: the button comes into the open room and the others make room
        _available = true;
        bloc.changed();
        await t.idle();
        await t.pump();
        expect(find.byType(RoomGamesButton), findsOneWidget);
        expect(giftX(t), isNot(without));

        // and goes again with the bar as it was
        _available = false;
        bloc.changed();
        await t.idle();
        await t.pump();
        expect(find.byType(RoomGamesButton), findsNothing);
        expect(giftX(t), without);
      });
    }
  });

  group('RoomGamesAvailability follows the real user-data bloc only while somebody listens', () {
    test('a change of the answer is told to the listener, a change of the bloc that leaves it alone is not, and after the last one leaves nothing is followed', () async {
      final bloc = _UserBloc();
      GetIt.instance.registerSingleton<FetchUserDataBloc>(bloc);
      Places.register(roomGamesPickerPlace, _picker());
      final availability = RoomGamesAvailability();
      expect(availability.isFollowing, isFalse);

      var told = 0;
      void listener() => told++;
      availability.addListener(listener);
      expect(availability.isFollowing, isTrue);

      bloc.changed();
      await Future<void>.delayed(Duration.zero);
      expect(told, 0, reason: 'the user data changed but the answer did not: the bar is not built again');

      _available = false;
      bloc.changed();
      await Future<void>.delayed(Duration.zero);
      expect(told, 1);

      bloc.changed();
      await Future<void>.delayed(Duration.zero);
      expect(told, 1, reason: 'the same answer is told once');

      _available = true;
      bloc.changed();
      await Future<void>.delayed(Duration.zero);
      expect(told, 2);

      availability.removeListener(listener);
      expect(availability.isFollowing, isFalse);
      _available = false;
      bloc.changed();
      await Future<void>.delayed(Duration.zero);
      expect(told, 2, reason: 'nobody follows after the bar is gone');
    });

    test('with no user-data bloc registered it follows nothing and throws nothing', () {
      final availability = RoomGamesAvailability();
      void listener() {}
      expect(() => availability.addListener(listener), returnsNormally);
      availability.removeListener(listener);
    });
  });

  for (final lang in ['en', 'ar']) {
    testWidgets('golden at 360 wide, $lang: the games button next to the other bar buttons', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = lang == 'ar' ? TextDirection.rtl : TextDirection.ltr;
      Places.register(roomGamesPickerPlace, _picker());
      await tester.pumpWidget(_host(
        RepaintBoundary(
          key: const ValueKey('bar'),
          child: Container(
            width: 330,
            height: 64,
            color: const Color(0xFF2B2B3A),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                const SizedBox(width: 30, height: 30, child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white54))),
                const SizedBox(width: 30, height: 30, child: DecoratedBox(decoration: BoxDecoration(color: Colors.white54))),
                Builder(builder: (c) => roomGamesBarButton.builder.build(c, _viewer)!),
              ],
            ),
          ),
        ),
        dir: dir,
      ));
      await tester.runAsync(() => precacheImage(AssetImage(RoomAssets.gamesBar), tester.element(find.byType(RoomGamesButton))));
      await tester.pump();
      await tester.pump();
      await expectLater(find.byKey(const ValueKey('bar')), matchesGoldenFile('goldens/room_games_button_$lang.png'));
    });
  }
}
