// The "seat lost" notice (kit 4.0.2 onSeatLost) is said in the user's language: the words are keys of the server's texts, and `RoomSeatLostNotice.show` translates them. With the
// Arabic texts on the device the user reads Arabic, and the words still follow the reason.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/engine_state/room_seat_lost_notice.dart';
import 'package:general/src/features/room/room_strings.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart' show UTDSeatLostReason;

/// What the server's Arabic texts hold for the two keys (Modules/VoiceRooms/Resources/i18n/app/ar.json).
const _released = 'تم تحرير مقعدك أثناء انقطاع الاتصال. اضغط على أي مقعد لتجلس من جديد.';
const _taken = 'جلس شخص آخر على مقعدك أثناء انقطاع الاتصال.';

class _ArabicTexts extends AssetLoader {
  const _ArabicTexts();

  @override
  Future<Map<String, dynamic>> load(String path, Locale locale) async => {
        RoomStrings.seatLostReleased: _released,
        RoomStrings.seatLostTaken: _taken,
      };
}

void main() {
  late Directory tmp;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('seat_lost_ar');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
    await EasyLocalization.ensureInitialized();
  });
  tearDownAll(() async {
    await Hive.close();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold the box file for a moment.
    }
  });

  Future<BuildContext> open(WidgetTester tester) async {
    await tester.pumpWidget(EasyLocalization(
      path: 'unused',
      fallbackLocale: const Locale('en'),
      saveLocale: false,
      assetLoader: const _ArabicTexts(),
      startLocale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      child: Builder(
        builder: (context) => ScreenUtilInit(
          designSize: const Size(360, 740),
          builder: (_, __) => MaterialApp(
            navigatorKey: navKey,
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            home: const Scaffold(body: SizedBox.shrink()),
          ),
        ),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await tester.pump();
    return navKey.currentContext!;
  }

  testWidgets('the seat lost notice is in Arabic, and the words follow the reason', (tester) async {
    final context = await open(tester);

    RoomSeatLostNotice.show(context, UTDSeatLostReason.released);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(_released), findsOneWidget);
    expect(find.text(_taken), findsNothing);
    expect(find.textContaining('Your seat was released'), findsNothing, reason: 'the English key is not what the user reads');
    await tester.pump(const Duration(seconds: 10));

    RoomSeatLostNotice.show(navKey.currentContext!, UTDSeatLostReason.taken);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(_taken), findsOneWidget);
    expect(find.textContaining('Someone else took your seat'), findsNothing);
    await tester.pump(const Duration(seconds: 10));
  });
}
