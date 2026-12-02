// The kit (4.0) keeps getting a dropped connection back for up to 20 minutes, and the room said nothing the whole time. While the connection is
// `reconnecting` a small bar tells so, under the header (the exit button is above it) and takes no touch; it hides the moment the connection is back.
// The pictures: light and dark, Arabic and English, 360 wide. Renew with: flutter test test/features/room/room_reconnecting_banner_test.dart --update-goldens
import 'dart:io';

import 'package:easy_localization/src/localization.dart';
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/features/room/presentation/engine_state/room_reconnecting_banner.dart';
import 'package:general/src/features/room/room_strings.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

import '../../support/golden_fonts.dart';

class _Kit extends UTDRoomController {
  _Kit() : super(tokenProvider: (_) async => throw const UTDTokenDeniedException());

  final ValueNotifier<UTDConnectionState> state = ValueNotifier(UTDConnectionState.connected);

  @override
  ValueNotifier<UTDConnectionState> get connectionState => state;
}

const _arabic = 'جاري إعادة الاتصال...';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('room_reconnecting_banner').path));

  tearDown(() => AppThemeMode.setForTest(null));

  void language(String code) => Localization.load(
        Locale(code),
        translations: Translations(code == 'ar' ? {RoomStrings.reconnecting: _arabic} : <String, dynamic>{}),
      );

  /// A room: a purple picture, a header strip with an exit button at the top, and the banner under the header.
  Widget room(ValueListenable<UTDRoomController?> controller, {TextDirection direction = TextDirection.ltr, VoidCallback? onTapUnder, Color picture = const Color(0xFF3A2A5C)}) => ScreenUtilInit(
        designSize: const Size(360, 740),
        builder: (_, __) => AppLook(
          builder: (context, look) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: goldenTheme(look.theme),
            home: Directionality(
              textDirection: direction,
              child: Scaffold(
                body: Stack(
                  children: [
                    Positioned.fill(child: ColoredBox(color: picture)),
                    Positioned(top: 40, left: 0, right: 0, height: 56, child: Container(key: const ValueKey('header'), color: const Color(0x33000000), alignment: AlignmentDirectional.centerEnd, child: const Icon(Icons.exit_to_app, key: ValueKey('exit'), color: Colors.white))),
                    Positioned(top: 96, left: 0, right: 0, height: 400, child: GestureDetector(key: const ValueKey('under'), behavior: HitTestBehavior.opaque, onTap: onTapUnder)),
                    RoomReconnectingBanner(controller: controller, topOffset: () => 96),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Future<void> setUpScreen(WidgetTester tester) async {
    await tester.runAsync(loadGoldenFonts);
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('shows while reconnecting, hides when connected again, and not before the kit exists', (tester) async {
    await setUpScreen(tester);
    language('en');
    final kit = _Kit();
    final holder = ValueNotifier<UTDRoomController?>(null);
    await tester.pumpWidget(room(holder));
    expect(find.byKey(const ValueKey('room_reconnecting_banner')), findsNothing, reason: 'no kit yet');

    holder.value = kit;
    await tester.pump();
    expect(find.byKey(const ValueKey('room_reconnecting_banner')), findsNothing, reason: 'connected');

    kit.state.value = UTDConnectionState.connecting;
    await tester.pump();
    expect(find.byKey(const ValueKey('room_reconnecting_banner')), findsNothing, reason: 'the first connect has its own layer');

    kit.state.value = UTDConnectionState.reconnecting;
    await tester.pump();
    expect(find.byKey(const ValueKey('room_reconnecting_banner')), findsOneWidget);
    expect(find.text(RoomStrings.reconnecting), findsOneWidget, reason: 'the text is the translation key (English here)');

    kit.state.value = UTDConnectionState.connected;
    await tester.pump();
    expect(find.byKey(const ValueKey('room_reconnecting_banner')), findsNothing, reason: 'back: gone at once');
    holder.dispose();
  });

  testWidgets('sits under the header (the exit button is not covered) and takes no touch', (tester) async {
    await setUpScreen(tester);
    language('en');
    final kit = _Kit()..state.value = UTDConnectionState.reconnecting;
    var taps = 0;
    await tester.pumpWidget(room(ValueNotifier<UTDRoomController?>(kit), onTapUnder: () => taps++));
    await tester.pump();

    final banner = tester.getRect(find.byKey(const ValueKey('room_reconnecting_banner')));
    final header = tester.getRect(find.byKey(const ValueKey('header')));
    final exit = tester.getRect(find.byKey(const ValueKey('exit')));
    expect(banner.top, greaterThanOrEqualTo(header.bottom), reason: 'under the header');
    expect(banner.overlaps(exit), isFalse, reason: 'the exit button stays free');
    expect(banner.width, lessThan(360), reason: 'a small bar, not a wall');
    expect(banner.height, inInclusiveRange(28, 32), reason: 'a capsule for a 12sp line, ${banner.height}px');
    expect(tester.getSize(find.byKey(const ValueKey('room_reconnecting_spinner'))), const Size(14, 14), reason: 'the spinner is a 14 square');

    // a touch on the bar goes through it to what is under
    await tester.tapAt(banner.center);
    expect(taps, 1, reason: 'the room under the bar stays usable');
  });

  double ratio(Color a, Color b) {
    final la = a.computeLuminance() + 0.05;
    final lb = b.computeLuminance() + 0.05;
    return la > lb ? la / lb : lb / la;
  }

  testWidgets('the text reads on a LIGHT room picture: the white ink against the bar over white and over a light photo-like colour is at least 4.5', (tester) async {
    await setUpScreen(tester);
    language('en');
    final kit = _Kit()..state.value = UTDConnectionState.reconnecting;
    for (final picture in [Colors.white, const Color(0xFFF2E9D8), const Color(0xFFBFE3F5)]) {
      await tester.pumpWidget(room(ValueNotifier<UTDRoomController?>(kit), picture: picture));
      await tester.pump();
      final bar = tester.widget<Container>(find.byKey(const ValueKey('room_reconnecting_banner')));
      final scrim = (bar.decoration! as BoxDecoration).color!;
      final over = Color.alphaBlend(scrim, picture);
      expect(ratio(AppRole.onCover, over), greaterThanOrEqualTo(4.5), reason: 'ink ${AppRole.onCover} on the bar $over over $picture');
    }
  });

  testWidgets('a loading picture set by the admin does not make the bar taller', (tester) async {
    await setUpScreen(tester);
    language('en');
    final previous = ConstantsManager.loadingAnimationUrl;
    addTearDown(() => ConstantsManager.loadingAnimationUrl = previous);
    ConstantsManager.loadingAnimationUrl = 'https://example.test/loading.png';
    final kit = _Kit()..state.value = UTDConnectionState.reconnecting;
    await tester.pumpWidget(room(ValueNotifier<UTDRoomController?>(kit)));
    await tester.pump();
    expect(tester.getSize(find.byKey(const ValueKey('room_reconnecting_banner'))).height, inInclusiveRange(28, 32));
    expect(tester.getSize(find.byKey(const ValueKey('room_reconnecting_spinner'))), const Size(14, 14));
  });

  testWidgets('picture on a light room, white', (tester) async {
    await setUpScreen(tester);
    language('en');
    final kit = _Kit()..state.value = UTDConnectionState.reconnecting;
    await tester.pumpWidget(RepaintBoundary(key: const ValueKey('shot'), child: room(ValueNotifier<UTDRoomController?>(kit), picture: Colors.white)));
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('goldens/room_reconnecting_banner_on_white.png'));
  });

  for (final dark in [false, true]) {
    for (final code in ['en', 'ar']) {
      final name = '${dark ? 'dark' : 'light'}_$code';
      testWidgets('picture, $name', (tester) async {
        await setUpScreen(tester);
        AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
        language(code);
        final kit = _Kit()..state.value = UTDConnectionState.reconnecting;
        await tester.pumpWidget(RepaintBoundary(key: const ValueKey('shot'), child: room(ValueNotifier<UTDRoomController?>(kit), direction: code == 'ar' ? TextDirection.rtl : TextDirection.ltr)));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text(code == 'ar' ? _arabic : RoomStrings.reconnecting), findsOneWidget);
        await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('goldens/room_reconnecting_banner_$name.png'));
      });
    }
  }
}
