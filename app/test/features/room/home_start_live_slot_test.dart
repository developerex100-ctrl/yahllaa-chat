import 'package:general/src/core/base/slots.dart' show homeTabs;
import 'package:general/src/features/live/presentation/widgets/start_live_icon.dart';
import 'package:general/src/features/live/live_module.dart' show liveHomeTab;
import 'home_tabs_registration.dart' show homeFeatureRows;
import 'package:general/src/features/live/live_config.dart';
import 'package:general/src/features/room/room_config.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/core/widgets/home_actions_row.dart';
import 'package:general/src/features/room/domain/use_case/fetch_my_room_data_uc.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_bloc.dart';
import 'package:general/src/features/room/presentation/my_rooms/bloc/fetch_my_room_data_state.dart';
import 'package:general/src/features/room/presentation/home_actions/start_live_home_action.dart';
import 'package:general/src/features/room/room_module.dart';
import 'package:get_it/get_it.dart';

class _Uc extends Fake implements FetchMyRoomDataUc {}

class _Bloc extends FetchMyRoomDataBloc {
  _Bloc() : super(fetchMyRoomDataUc: _Uc());

  // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
  void put(FetchMyRoomDataState s) => emit(s);
}

/// "Start a live" on the home headers belongs to the room feature: the headers
/// only draw whatever registered it, each with its own icon, and a base
/// without the room feature has no such button.
void main() {
  late _Bloc bloc;

  setUp(() {
    bloc = _Bloc();
    GetIt.instance.registerSingleton<FetchMyRoomDataBloc>(bloc);
    RoomConfig.audioRoomsEnabled = true;
    liveEnabled.value = false;
  });

  tearDown(() async {
    homeActions.clear();
    homeTabs.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = false;
    liveEnabled.value = false;
    await GetIt.instance.reset();
  });

  Widget host(
          {Map<String, HomeGlyphBuilder> glyphs = const {},
          Set<String> exclude = const {}}) =>
      MaterialApp(
        home: Scaffold(
          body: HomeActionsRow(
            color: const Color(0xFF123456),
            size: 28,
            glyphs: glyphs,
            exclude: exclude,
          ),
        ),
      );

  void loaded() =>
      bloc.put(const FetchMyRoomDataState(requestState: RequestState.loaded));

  testWidgets('shows nothing until the user\'s rooms have loaded',
      (tester) async {
    homeActions.register(startLiveHomeAction);
    await tester.pumpWidget(host());
    expect(find.byIcon(Icons.add_circle_outline), findsNothing);
    loaded();
    await tester.pump();
    expect(find.byIcon(Icons.add_circle_outline), findsOneWidget);
  });

  testWidgets('a header without its own glyph gets the room plus in its ink, never the live camera',
      (tester) async {
    homeActions.register(startLiveHomeAction);
    loaded();
    await tester.pumpWidget(host());
    final icon = tester.widget<Icon>(find.byIcon(Icons.add_circle_outline));
    expect(icon.color, const Color(0xFF123456));
    expect(icon.size, 28);
    expect(find.byType(StartLiveIcon), findsNothing, reason: "the camera is the live feature's start_live_broadcast button");
  });

  testWidgets('a header draws its own glyph, handed its ink and size',
      (tester) async {
    homeActions.register(startLiveHomeAction);
    loaded();
    await tester.pumpWidget(host(glyphs: {
      startLiveActionId: (c, s) => Text('mine ${c.toARGB32()} $s'),
    }));
    expect(find.text('mine ${0xFF123456} 28.0'), findsOneWidget);
    expect(find.byIcon(Icons.add_circle_outline), findsNothing);
  });

  testWidgets('no audio rooms: no room button', (tester) async {
    RoomConfig.audioRoomsEnabled = false;
    homeActions.register(startLiveHomeAction);
    loaded();
    await tester.pumpWidget(host());
    expect(find.byIcon(Icons.add_circle_outline), findsNothing);
  });

  testWidgets("lives alone do not show the room button: the live camera is the live feature's own button (owner 11-27: two icons, two pages)", (tester) async {
    RoomConfig.audioRoomsEnabled = false;
    liveEnabled.value = true;
    homeTabs.register(liveHomeTab);
    homeFeatureRows();
    homeActions.register(startLiveHomeAction);
    loaded();
    await tester.pumpWidget(host());
    expect(find.byIcon(Icons.add_circle_outline), findsNothing);
    expect(find.byType(StartLiveIcon), findsNothing);
  });

  testWidgets('closing the rooms feature removes it', (tester) async {
    homeActions.register(startLiveHomeAction);
    loaded();
    AppFeatures.applyFromJson({'voice_rooms': {'enabled': false}});
    await tester.pumpWidget(host());
    expect(find.byIcon(Icons.add_circle_outline), findsNothing);
  });

  testWidgets('a header can leave an action out by id', (tester) async {
    homeActions.register(startLiveHomeAction);
    loaded();
    await tester.pumpWidget(host(exclude: {startLiveActionId}));
    expect(find.byIcon(Icons.add_circle_outline), findsNothing);
  });

  test('the room module registers it', () {
    RoomModule().registerDependencies(GetIt.asNewInstance());
    expect(homeActions.all.map((a) => a.id), contains(startLiveActionId));
  });

  String flat(String p) =>
      File(p).readAsStringSync().replaceAll(RegExp(r'\s+'), '');

  test('every header gives the start-live action its own glyph, by its id', () {
    for (final path in [
      'lib/src/features/room/presentation/home_rooms/view/rooms_sticky_home.dart',
      'lib/src/features/room/home_looks/header_tabs/widgets/bar_games_header_bar.dart',
      'lib/src/features/room/home_looks/chip_filters/widgets/slim_header_bar.dart',
    ]) {
      expect(flat(path).contains("'start_live':(color,size)=>"), isTrue, reason: "$path must key the room's glyph by 'start_live'");
      expect(flat(path).contains("'start_live_broadcast'"), isFalse, reason: "$path must not draw the live camera: it is the broadcast page's (owner 11-29)");
    }
    // The base's tab header names its skin; the action draws its own glyph there.
    expect(
        flat('lib/src/features/room/presentation/home/view/components/tab_bar_body.dart').contains('skin:homeTabSkin'),
        isTrue);
  });

  test('the two default headers never draw the ranking trophy', () {
    for (final path in [
      'lib/src/features/room/presentation/home_rooms/view/rooms_sticky_home.dart',
    ]) {
      expect(flat(path).contains("exclude:const{'ranking'}"), isTrue,
          reason: '$path would show the trophy its header never had');
    }
    // The tab header says its skin; ranking is hidden in it.
    expect(flat('lib/src/features/ranking/ranking_module.dart').contains('hiddenIn:{homeTabSkin}'), isTrue);
  });

  test('no home header builds the start-live button itself any more', () {
    for (final path in [
      'lib/src/features/room/presentation/home_rooms/view/rooms_sticky_home.dart',
      'lib/src/features/room/presentation/home/view/components/tab_bar_body.dart',
      'lib/src/features/room/home_looks/header_tabs/widgets/bar_games_header_bar.dart',
      'lib/src/features/room/home_looks/chip_filters/widgets/slim_header_bar.dart',
    ]) {
      expect(File(path).readAsStringSync().contains('startFromHomeHeader'),
          isFalse,
          reason: '$path still wires the room feature directly');
    }
  });

  test('the header action no longer offers a chooser between a room and a live (owner 11-27: two icons, two pages)', () {
    final src = File('lib/src/features/room/presentation/home_actions/start_live_home_action.dart').readAsStringSync();
    expect(src.contains('showChooser'), isFalse);
    expect(src.contains('hasChooser'), isFalse);
    expect(src.contains('enterOwnedRoom'), isTrue, reason: 'it goes straight into the room');
  });

  test('the mico home draws neither the live camera nor the room button; the Audio page draws the room button', () {
    final home = flat('lib/src/features/room/home_looks/mico/mico_header_bar.dart');
    expect(home.contains("exclude:const{'start_live'}"), isTrue);
    expect(home.contains("'start_live_broadcast'"), isFalse);
    final audio = flat('lib/src/features/room/home_looks/mico/mico_audio_page.dart');
    expect(audio.contains('startLiveHomeAction.builder'), isTrue);
    expect(audio.contains('startLiveActionId:micoStartRoomGlyph'), isTrue);
  });
}
