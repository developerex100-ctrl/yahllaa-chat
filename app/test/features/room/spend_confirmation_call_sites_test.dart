import 'package:general/src/features/wallet/wallet_strings.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/wallet/spend/wallet_spend_places.dart';
import 'dart:io';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/wallet/spend/spend_confirm_dialog.dart';
import 'package:general/src/components/spend_price/price_parse.dart';
import 'package:general/src/features/wallet/spend/spend_guard.dart';
import 'package:general/src/features/room/domain/entities/create_paid_room_entity.dart';
import 'package:general/src/features/room/engine/message_input.dart';
import 'package:general/src/features/room/presentation/create_room/view/components/audio_room_charge.dart';

/// The room purchase buttons behind SpendGuard (#108).
void main() {
  setUp(registerSpendPlaces);
  tearDown(Places.clear);
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_spend_call_sites_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  tearDown(() async => di.reset());

  Widget app(Widget home) => ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          home: Scaffold(body: home),
          onGenerateRoute: (settings) => MaterialPageRoute(
            settings: settings,
            builder: (_) => Scaffold(body: Text('route:${settings.name}')),
          ),
        ),
      );

  /// AnimatedDialog's confirm button sits in an InkWell with onDoubleTap, so
  /// a tap resolves only after the double-tap window.
  Future<void> tapDialogButton(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  }

  group('Special bar', () {
    testWidgets('an unread special_message_coin is unknown, never "Free" (the '
        'server charges its own default)', (tester) async {
      SpendGuard.quoteLoader =
          ({String? priceConfigKey}) async => const SpendQuote(balance: 500);
      // Nothing has read special_message_coin in this process: the same state as
      // a failed read or a client with no row.
      expect(InRoomMessageInput.specialMessagePrice, isNull);
      await tester.pumpWidget(app(Builder(
        builder: (context) => TextButton(
          onPressed: () => InRoomMessageInput.confirmSpecialMessage(context),
          child: const Text('bar'),
        ),
      )));

      await tester.tap(find.text('bar'));
      await tester.pumpAndSettle();

      expect(find.text(WalletStrings.free), findsNothing);
      expect(find.byKey(SpendConfirmDialog.unknownPriceKey), findsOneWidget);
    });
  });

  group('Paid audio room: room_settings is re-read for every create', () {
    late List<AudioRoomCharge> results;

    Widget createButton(Future<CreatePaidRoomEntity?> Function() settings) =>
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => results.add(await confirmAudioRoomCharge(
                context,
                loadSettings: settings,
                roomName: 'Night talk')),
            child: const Text('create'),
          ),
        );

    setUp(() {
      results = [];
      SpendGuard.quoteLoader =
          ({String? priceConfigKey}) async => const SpendQuote(balance: 900);
    });

    testWidgets('free per room_settings: no confirm, the create goes out',
        (tester) async {
      await tester.pumpWidget(app(createButton(() async =>
          const CreatePaidRoomEntity(isPaidRoom: false, paidRoomAmount: ''))));
      await tester.tap(find.text('create'));
      await tester.pumpAndSettle();

      expect(find.byType(SpendConfirmDialog), findsNothing);
      expect(results.single.proceed, isTrue);
      expect(results.single.price, isNull);
    });

    testWidgets('paid, and nobody can take the payment: the create never goes out',
        (tester) async {
      Places.clear();
      await tester.pumpWidget(app(createButton(() async =>
          const CreatePaidRoomEntity(isPaidRoom: true, paidRoomAmount: '300'))));
      await tester.tap(find.text('create'));
      await tester.pumpAndSettle();
      expect(find.byType(SpendConfirmDialog), findsNothing);
      expect(results.single.proceed, isFalse);
    });

    testWidgets('paid, and the wallet answers "not approved": the create never goes out',
        (tester) async {
      Places.clear();
      Places.register(
        'wallet.confirm_spend',
        PlaceEntry(id: 'wallet', feature: 'wallet', data: {
          'call': (Map<String, Object?> a) async => {'approved': false, 'price': 300},
        }),
      );
      await tester.pumpWidget(app(createButton(() async =>
          const CreatePaidRoomEntity(isPaidRoom: true, paidRoomAmount: '300'))));
      await tester.tap(find.text('create'));
      await tester.pumpAndSettle();
      expect(results.single.proceed, isFalse);
    });

    testWidgets('free: the wallet is never asked', (tester) async {
      var asked = 0;
      Places.clear();
      Places.register(
        'wallet.confirm_spend',
        PlaceEntry(id: 'wallet', feature: 'wallet', data: {
          'call': (Map<String, Object?> a) async {
            asked++;
            return {'approved': false};
          },
        }),
      );
      await tester.pumpWidget(app(createButton(() async =>
          const CreatePaidRoomEntity(isPaidRoom: false, paidRoomAmount: ''))));
      await tester.tap(find.text('create'));
      await tester.pumpAndSettle();
      expect(asked, 0);
      expect(results.single.proceed, isTrue);
    });

    testWidgets('paid now (switched on mid-session): confirm at the fresh '
        'price; Confirm lets it go out once', (tester) async {
      var reads = 0;
      await tester.pumpWidget(app(createButton(() async {
        reads++;
        return const CreatePaidRoomEntity(
            isPaidRoom: true, paidRoomAmount: '300');
      })));
      await tester.tap(find.text('create'));
      await tester.pumpAndSettle();

      expect(reads, 1);
      expect(find.text('300'), findsOneWidget);
      await tapDialogButton(tester, StringManager.confirm);
      expect(results.single, (proceed: true, price: 300));
    });

    testWidgets('room_settings failed: still confirms, price unknown; Cancel '
        'sends nothing', (tester) async {
      await tester.pumpWidget(app(createButton(() async => null)));
      await tester.tap(find.text('create'));
      await tester.pumpAndSettle();

      expect(find.byType(SpendConfirmDialog), findsOneWidget);
      expect(find.byKey(SpendConfirmDialog.unknownPriceKey), findsOneWidget);
      await tester.tap(find.text(StringManager.cancel));
      await tester.pumpAndSettle();
      expect(results.single.proceed, isFalse);
    });
  });
}
