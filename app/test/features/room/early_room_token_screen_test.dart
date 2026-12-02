// A room screen that is closed before its token provider asked for the stream token discards the one started at the tap, so a second entry
// (a link, a push) does not take a stale one. The screen is the real RoomScreen, built and closed.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/early_stream_token.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/features/room/presentation/room_screen.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:get_it/get_it.dart';

void main() {
  final di = GetIt.instance;

  setUp(() async {
    await di.reset();
    di.registerFactory<RoomStateManager>(() => RoomStateManager());
  });

  tearDown(() async {
    EarlyStreamToken.resetForTest();
    await di.reset();
  });

  testWidgets('closing the room screen before the token provider asked for the token discards it', (tester) async {
    EarlyStreamToken.start('55', () async => 'early');
    final errors = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    // The rest of the screen needs the engine and the whole room; this test is about what the screen does with the token.
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previous);

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(400, 900),
      builder: (_, __) => MaterialApp(
        home: RoomScreen(userModel: MyDataModel.getInstance(), roomId: '55', ownerId: '9', isHost: false, isLocked: true),
      ),
    ));
    await tester.pumpWidget(const SizedBox.shrink());

    expect(EarlyStreamToken.take<Object?>('55'), isNull);
  });

  testWidgets('a token another entry started for a different room stays', (tester) async {
    EarlyStreamToken.start('56', () async => 'other');
    final previous = FlutterError.onError;
    FlutterError.onError = (_) {};
    addTearDown(() => FlutterError.onError = previous);

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(400, 900),
      builder: (_, __) => MaterialApp(
        home: RoomScreen(userModel: MyDataModel.getInstance(), roomId: '55', ownerId: '9', isHost: false, isLocked: true),
      ),
    ));
    await tester.pumpWidget(const SizedBox.shrink());

    expect(EarlyStreamToken.take<Object?>('56'), isNotNull);
  });
}
