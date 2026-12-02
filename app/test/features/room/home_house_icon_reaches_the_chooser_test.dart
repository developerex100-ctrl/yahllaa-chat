import 'package:general/src/core/base/slots.dart' show homeTabs;
import 'package:general/src/features/live/live_module.dart' show liveHomeTab;
import 'home_tabs_registration.dart' show homeFeatureRows;
import 'package:general/src/features/live/live_config.dart';
import 'package:general/src/features/room/room_config.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:general/src/core/ui/color_manager.dart';
import 'package:general/src/features/room/room_assets.dart';
import 'package:general/src/features/room/room_strings.dart';
import 'package:easy_localization/easy_localization.dart' show StringTranslateExtension;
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
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:general/src/components/utd_stream/start_live_port.dart';
import 'package:general/src/core/index.dart' show RequestState;
import 'package:get_it/get_it.dart';

class _Manager extends Fake implements RoomStateManager {
  @override
  bool get isInRoom => false;
}

class _Uc extends Fake implements FetchMyRoomDataUc {}

class _Bloc extends FetchMyRoomDataBloc {
  _Bloc() : super(fetchMyRoomDataUc: _Uc());

  // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
  void put(FetchMyRoomDataState s) => emit(s);
}

/// v26: Dina tapped the house icon next to the search of the home and "nothing happened". That house is the start-live action in the tab header
/// (its glyph there is the house): a tap must reach the audio / live chooser, or the user's own room.
void main() {
  late _Bloc bloc;
  var asked = 0;

  setUp(() {
    asked = 0;
    bloc = _Bloc();
    GetIt.instance.registerSingleton<FetchMyRoomDataBloc>(bloc);
    GetIt.instance.registerSingleton<RoomStateManager>(_Manager());
    RoomConfig.audioRoomsEnabled = true;
    liveEnabled.value = true;
    homeTabs.register(liveHomeTab);
    homeFeatureRows();
    homeActions.register(startLiveHomeAction);
    StartLivePort.provideChooser((_) async => asked++);
    bloc.put(const FetchMyRoomDataState(requestState: RequestState.loaded));
  });

  tearDown(() async {
    StartLivePort.clear();
    homeActions.clear();
    homeTabs.clear();
    AppFeatures.reset();
    RoomConfig.audioRoomsEnabled = false;
    liveEnabled.value = false;
    await GetIt.instance.reset();
  });

  // owner 11-27 (two icons, two pages): the room button is a plus that opens the user's own room; the camera is the live feature's own button
  Finder startLiveIcon() => find.byIcon(Icons.add_circle_outline);

  testWidgets('the tab header draws the open-room icon, in its ink and with a spoken label, and no house', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: HomeActionsRow(color: Color(0xFF123456), size: 28, skin: homeTabSkin)),
    ));

    expect(startLiveIcon(), findsOneWidget);
    expect(find.byIcon(Icons.home_rounded), findsNothing, reason: 'the house read as "Home" and is gone from the header');
    expect(tester.widget<Icon>(startLiveIcon()).color, const Color(0xFF123456), reason: 'the ink is from the header, not fixed');
    expect(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == RoomStrings.startLive.tr() && w.properties.button == true), findsOneWidget, reason: 'the spoken label');
    final box = tester.widget<ColoredBox>(find.ancestor(of: startLiveIcon(), matching: find.byType(ColoredBox)).first);
    expect(box.color, ColorManager.transparent, reason: 'the box under the picture only takes the tap, it paints nothing');
    handle.dispose();
  });

  testWidgets('tapping the open-room icon of the tab header does not open the audio / live chooser any more', (tester) async {
    final routes = <String?>[];
    await tester.pumpWidget(MaterialApp(
      onGenerateRoute: (s) {
        routes.add(s.name);
        return MaterialPageRoute<void>(settings: s, builder: (_) => const SizedBox());
      },
      home: const Scaffold(body: HomeActionsRow(color: Color(0xFF123456), size: 28, skin: homeTabSkin)),
    ));

    await tester.tap(startLiveIcon());
    await tester.pump();

    expect(asked, 0, reason: 'there is no chooser any more');
    expect(routes, contains('/create_room_page'), reason: 'the tap goes to the user own room (a user with no room is taken to create one)');
  });
}
