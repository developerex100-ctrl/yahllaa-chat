import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/utils/cache/secure_token_store.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_api.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_cubit.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_models.dart';
import 'package:general/src/features/wallet/diamonds/user_diamond_panel.dart';

/// What protects the money of the diamond exchange on the app side: the request carries the attempt key and the coins the screen
/// promised, one attempt is one key until the server answers, a second press while one is in flight sends nothing, and the confirm
/// window names the diamonds that leave.

class _Recorder implements HttpClientAdapter {
  final seen = <RequestOptions>[];
  int status = 200;
  Object body = {
    'data': {'coins': 4, 'diamonds_taken': 20, 'diamond_balance': 3, 'coin_balance': 4, 'replayed': false}
  };

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    seen.add(options);
    return ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

class _Api implements UserDiamondApi {
  final sent = <({int amount, int coins, String key})>[];
  Completer<void>? hold;
  Object? fail;
  int balance = 23;

  @override
  Future<UserDiamondSummary> summary() async => UserDiamondSummary(balance: balance, rate: 5);

  @override
  Future<({List<UserDiamondLine> lines, bool hasMore})> log(int page) async => (lines: <UserDiamondLine>[], hasMore: false);

  @override
  Future<UserDiamondConversion> convert({required int amount, required int expectedCoins, required String key}) async {
    sent.add((amount: amount, coins: expectedCoins, key: key));
    if (hold != null) await hold!.future;
    if (fail != null) throw fail!;
    return UserDiamondConversion(coins: expectedCoins, taken: expectedCoins * 5, diamondBalance: balance - expectedCoins * 5, coinBalance: 0);
  }
}

Future<UserDiamondCubit> _ready(_Api api, {List<String>? keys}) async {
  var n = 0;
  final cubit = UserDiamondCubit(api, newKey: () => (keys ?? ['k1', 'k2', 'k3', 'k4'])[n++]);
  await cubit.load();
  return cubit;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the real api over a recording transport', () {
    late _Recorder adapter;
    late UserDiamondApi api;

    setUp(() async {
      DioFactory.cacheStore = MemCacheStore();
      adapter = _Recorder();
      final factory = DioFactory.forTest();
      factory.dio.httpClientAdapter = adapter;
      try {
        await SecureTokenStore.savePrimaryToken('t');
      } catch (_) {}
      api = UserDiamondApi(factory);
    });
    tearDown(() async {
      try {
        await SecureTokenStore.savePrimaryToken('');
      } catch (_) {}
    });

    test('convert sends the Idempotency-Key header and the amount with the coins promised', () async {
      final done = await api.convert(amount: 20, expectedCoins: 4, key: 'attempt-77');
      final request = adapter.seen.single;
      expect(request.method, 'POST');
      expect(request.path, endsWith('/wallets/user-diamonds/convert'));
      expect(request.headers['Idempotency-Key'], 'attempt-77');
      final data = request.data;
      final body = data is String ? jsonDecode(data) as Map : Map<String, dynamic>.from(data as Map);
      expect(body['amount'], 20);
      expect(body['expected_coins'], 4);
      expect(done.coins, 4);
      expect(done.taken, 20);
    });

    test('a moved price (409) comes back as a refusal with the new price, and a 422 as a plain refusal', () async {
      adapter
        ..status = 409
        ..body = {'message': 'price moved', 'data': {'diamonds_per_coin': 8}};
      await expectLater(
        api.convert(amount: 20, expectedCoins: 4, key: 'k'),
        throwsA(isA<UserDiamondRefusal>().having((r) => r.priceChanged, 'priceChanged', true).having((r) => r.newRate, 'newRate', 8)),
      );
      adapter
        ..status = 422
        ..body = {'message': 'not enough'};
      await expectLater(
        api.convert(amount: 20, expectedCoins: 4, key: 'k'),
        throwsA(isA<UserDiamondRefusal>().having((r) => r.priceChanged, 'priceChanged', false).having((r) => r.message, 'message', 'not enough')),
      );
    });
  });

  group('one attempt is one key', () {
    test('a second convert while one is in flight sends nothing', () async {
      final api = _Api()..hold = Completer<void>();
      final cubit = await _ready(api);
      final first = cubit.convert(amount: 20, expectedCoins: 4);
      final second = await cubit.convert(amount: 20, expectedCoins: 4);
      expect(second, isNull);
      api.hold!.complete();
      await first;
      expect(api.sent, hasLength(1));
    });

    test('a press repeated after a timeout carries the same key; the same amount after an answer gets a new one', () async {
      final api = _Api()..fail = Exception('timeout');
      final cubit = await _ready(api);
      await cubit.convert(amount: 20, expectedCoins: 4);
      await cubit.convert(amount: 20, expectedCoins: 4);
      expect(api.sent.map((s) => s.key), ['k1', 'k1'], reason: 'the first may have reached the server: the retry must be the same conversion');
      api.fail = null;
      await cubit.convert(amount: 20, expectedCoins: 4);
      expect(api.sent.last.key, 'k1');
      await cubit.convert(amount: 20, expectedCoins: 4);
      expect(api.sent.last.key, 'k2', reason: 'a finished conversion never lends its key to the next one');
    });

    test('a different amount or coins is a different attempt, and an explicit refusal renews the key', () async {
      final api = _Api()..fail = Exception('timeout');
      final cubit = await _ready(api);
      await cubit.convert(amount: 20, expectedCoins: 4);
      await cubit.convert(amount: 25, expectedCoins: 5);
      expect(api.sent.map((s) => s.key), ['k1', 'k2']);
      api.fail = const UserDiamondRefusal('no');
      await cubit.convert(amount: 25, expectedCoins: 5);
      await cubit.convert(amount: 25, expectedCoins: 5);
      expect(api.sent.map((s) => s.key), ['k1', 'k2', 'k2', 'k3']);
    });

    test('the same amount at a price that moved (other coins) is another attempt with a new key', () async {
      final api = _Api()..fail = Exception('timeout');
      final cubit = await _ready(api);
      await cubit.convert(amount: 20, expectedCoins: 4);
      await cubit.convert(amount: 20, expectedCoins: 5);
      await cubit.convert(amount: 20, expectedCoins: 5);
      expect(api.sent.map((s) => s.key), ['k1', 'k2', 'k2']);
    });
  });

  group('the confirm window', () {
    Widget host(UserDiamondCubit cubit) => ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(home: Scaffold(body: UserDiamondPanel(cubit: cubit))),
        );

    testWidgets('names the diamonds that leave next to the coins that arrive, and two presses on the button send one request', (t) async {
      final api = _Api()..hold = Completer<void>();
      final cubit = await _ready(api);
      await t.pumpWidget(host(cubit));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(UserDiamondPanel.amountFieldKey), '23');
      await t.pump();
      await t.ensureVisible(find.byKey(UserDiamondPanel.convertButtonKey));
      await t.pumpAndSettle();
      expect(find.text('20'), findsNothing);
      await t.tap(find.byKey(UserDiamondPanel.convertButtonKey));
      await t.pumpAndSettle();
      // the window: the diamonds that leave (20) and the coins that arrive (4) are both shown as numbers
      expect(find.text('20'), findsOneWidget, reason: 'the confirm window shows the diamonds taken, not only the coins');
      expect(find.text('4'), findsNWidgets(2));
      await t.tap(find.text('Convert').last);
      await t.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
      await t.pump();
      expect(api.sent, hasLength(1));
      // while it is in flight the button is not pressable: a second press opens nothing and sends nothing
      await t.tap(find.byKey(UserDiamondPanel.convertButtonKey), warnIfMissed: false);
      await t.pump(kDoubleTapTimeout + const Duration(milliseconds: 50));
      expect(find.text('Confirm conversion'), findsNothing);
      expect(api.sent, hasLength(1));
      api.hold!.complete();
      await t.pumpAndSettle();
      expect(api.sent, hasLength(1));
    });
  });
}
