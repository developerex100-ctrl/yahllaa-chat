// The app-wide "No internet connection" strip is core's. The room takes it down only while its own reconnecting bar is up (the kit says `reconnecting`,
// about 45 s after the network went): before that the kit is still `connected` and the user must see the strip. The claim lives in the bar, so it is
// released when the state changes and when the room closes (an exit, or one room replaced by another).
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/widgets/connection_bar.dart';
import 'package:general/src/features/room/presentation/engine_state/room_reconnecting_banner.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';
import 'package:utd_media_client/utd_media_client.dart' show DisconnectReason;
import 'package:utd_stream_sdk/utd_stream_sdk.dart' as sdk;
import 'sdk_connectivity_channel.dart';

class _Kit {
  _Kit() {
    c = UTDRoomController(tokenProvider: (r) async => UTDTokenResponse(token: 't', url: 'wss://x', roomName: '9904792'));
    c.debugSeedTokenRequest(const UTDTokenRequest(identity: '42', roomName: '9904792', roomOwnerId: '7', type: 'audio_room', role: 'audience'));
    c.session.debugClock(DateTime.now, (d) async {});
    c.session.rejoinTokenProvider = () async => sdk.UTDTokenResponse(token: 't', url: 'wss://x', roomName: '9904792', userToken: '');
    c.session.debugDialer = (token) => dial.future;
  }

  late final UTDRoomController c;
  final dial = Completer<void>();

  void dropForGood() => c.session.debugEngineDisconnected(DisconnectReason.reconnectAttemptsExceeded);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(mockSdkConnectivityChannel);

  final strip = find.byIcon(Icons.wifi_off);
  final banner = find.byKey(const ValueKey('room_reconnecting_banner'));

  late StreamController<bool> net;
  late ValueNotifier<UTDRoomController?> room;
  setUp(() {
    net = StreamController<bool>.broadcast();
    room = ValueNotifier<UTDRoomController?>(null);
  });
  tearDown(() => net.close());

  Future<void> host(WidgetTester tester, {bool withRoom = true}) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(360, 740),
      builder: (_, __) => MaterialApp(
        builder: (_, child) => ConnectionBarShell(connection: net.stream, initiallyConnected: true, child: child!),
        home: Scaffold(
          body: withRoom
              ? Stack(children: [RoomReconnectingBanner(key: ValueKey(room.value?.hashCode), controller: room, topOffset: () => 96)])
              : const SizedBox.shrink(),
        ),
      ),
    ));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  testWidgets('offline while the kit still says connected: the app-wide strip shows (the room has not said anything yet)', (tester) async {
    await tester.runAsync(() async {});
    final k = _Kit();
    room.value = k.c;
    await host(tester);
    net.add(false);
    await settle(tester);
    expect(k.c.connectionState.value, isNot(UTDConnectionState.reconnecting));
    expect(strip, findsOneWidget);
    expect(banner, findsNothing);
    k.c.dispose();
  });

  testWidgets('reconnecting takes the strip down and the room bar speaks; connected again leaves no bar at all; a new drop brings the strip back first', (tester) async {
    await tester.runAsync(() async {});
    final k = _Kit();
    room.value = k.c;
    await host(tester);
    net.add(false);
    await settle(tester);
    expect(strip, findsOneWidget);

    k.dropForGood();
    await settle(tester);
    expect(k.c.connectionState.value, UTDConnectionState.reconnecting);
    expect(banner, findsOneWidget);
    expect(strip, findsNothing, reason: 'the room draws its own bar, two bars at once is one too many');

    net.add(true);
    k.dial.complete();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await settle(tester);
    expect(k.c.connectionState.value, UTDConnectionState.connected);
    expect(banner, findsNothing);
    expect(strip, findsNothing, reason: 'online and connected: no bar');

    net.add(false);
    await settle(tester);
    expect(strip, findsOneWidget, reason: 'the claim was released with the reconnecting state: the next drop shows the strip until the kit speaks');
    k.c.dispose();
  });

  testWidgets('leaving the room while reconnecting releases the claim: the strip returns', (tester) async {
    await tester.runAsync(() async {});
    final k = _Kit();
    room.value = k.c;
    await host(tester);
    net.add(false);
    k.dropForGood();
    await settle(tester);
    expect(banner, findsOneWidget);
    expect(strip, findsNothing);

    await host(tester, withRoom: false);
    await settle(tester);
    expect(banner, findsNothing);
    expect(strip, findsOneWidget, reason: 'the room closed while still offline');
    k.c.dispose();
  });

  testWidgets('one room replaced by another: the old room releases and the new one claims, the strip never flashes through and no claim is left behind', (tester) async {
    await tester.runAsync(() async {});
    final a = _Kit();
    final b = _Kit();
    room.value = a.c;
    await host(tester);
    net.add(false);
    a.dropForGood();
    await settle(tester);
    expect(strip, findsNothing);

    // room B is entered (still offline) and has not given up yet: its kit says connected, so the strip shows
    room.value = b.c;
    await host(tester);
    await settle(tester);
    expect(banner, findsNothing);
    expect(strip, findsOneWidget, reason: 'room A is gone: its claim is released, room B has not claimed');

    b.dropForGood();
    await settle(tester);
    expect(banner, findsOneWidget);
    expect(strip, findsNothing);

    await host(tester, withRoom: false);
    await settle(tester);
    expect(strip, findsOneWidget, reason: 'both rooms are gone: the counter is back at zero, not stuck at one');
    a.c.dispose();
    b.c.dispose();
  });

  test('the room screen does not wrap itself in OwnsConnectionBar: that hides the strip for as long as the room is open, reconnecting or not', () {
    final screen = File('lib/src/features/room/presentation/room_screen.dart').readAsStringSync();
    expect(screen.contains('OwnsConnectionBar'), isFalse);
  });
}
