import 'package:easy_localization/easy_localization.dart';
import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/presentation/engine_state/room_engine_overlay.dart';
import 'package:general/src/features/room/presentation/engine_state/room_engine_state.dart';
import 'package:general/src/features/room/room_strings.dart';

/// Dina saw «Try again» in English under the Arabic notice: the kit's button draws the label it is given and the retry button was given the raw key.
void main() {
  setUp(() {
    Localization.load(
      const Locale('ar'),
      translations: Translations({RoomStrings.engineRetry: 'حاول مرة أخرى'}),
    );
  });

  testWidgets('the retry button reads in the language of the app', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = RoomEngineState()..failed();
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Stack(children: [
            RoomEngineOverlay(state: state, mode: null, topOffset: () => 100, onRetry: () {}, bottomBar: const SizedBox()),
          ]),
        ),
      ),
    ));
    await tester.pump();

    expect(find.text('حاول مرة أخرى'), findsOneWidget);
    expect(find.text(RoomStrings.engineRetry), findsNothing);
    state.dispose();
  });
}
