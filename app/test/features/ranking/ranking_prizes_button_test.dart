// The prize button of the ranking page: a cup in the top bar, drawn only for a board the server has prizes for, which opens the sheet of the places and
// what each is paid for the period that is open (the hourly tab shows the day's). A server without the feature (404), an empty answer or a board with no
// prize shows no button at all.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/ranking/data/model/rank_prizes_model.dart';
import 'package:general/src/features/ranking/presentation/rank_screen.dart';
import 'package:general/src/features/ranking/ranking_module.dart';

import 'ranking_server_fake.dart';

Map<String, dynamic> _range(int min, int max, List<Map<String, dynamic>> prizes) => {'min': min, 'max': max, 'image': '', 'prizes': prizes};

Map<String, dynamic> _coins(int amount) => {'kind': 'coins', 'name': null, 'image': '', 'amount': amount, 'days': null};

Map<String, dynamic> _answer({List daily = const [], List weekly = const [], List monthly = const []}) => {
  'board': 'x',
  'schedules': {'daily': daily, 'weekly': weekly, 'monthly': monthly},
};

/// The page keeps shimmering, so it never settles: a few frames are enough for a tap, a sheet or an answer.
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 150));
  }
}

final _button = find.byKey(const ValueKey('rank_prizes_button'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Hive.init(Directory.systemTemp.createTempSync('ranking_prizes_button').path);
  late RankingServerAdapter server;

  setUp(() async {
    server = RankingServerAdapter();
    await di.reset();
    di.registerSingleton<DioFactory>(RankingDioFactory(Dio()..httpClientAdapter = server));
    Places.clear();
    RankingModule().registerDependencies(di);
  });
  tearDown(() async {
    await di.reset();
    Places.clear();
  });

  Future<void> open(WidgetTester tester, int board) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(400, 900),
        builder: (_, __) => MaterialApp(home: RankScreen(initialIndex: board)),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  group('the answer', () {
    test('is read into ranges by schedule, and the hourly tab stands for the day', () {
      final p = RankPrizes.fromJson(_answer(daily: [_range(1, 1, [_coins(500)]), _range(2, 3, [_coins(100)])], monthly: [_range(1, 1, [_coins(9000)])]));
      expect(p.isEmpty, isFalse);
      expect(p.forTab(0).map((r) => [r.min, r.max]), [[1, 1], [2, 3]], reason: 'the hourly tab shows the day');
      expect(p.forTab(1).length, 2);
      expect(p.forTab(2), isEmpty, reason: 'weekly has none');
      expect(p.forTab(3).single.prizes.single.amount, 9000);
    });

    test('a whole number is read whether it comes as 3, 3.0 or "3"; anything else is left out', () {
      final p = RankPrizes.fromJson({
        'schedules': {
          'daily': [
            {'min': 1.0, 'max': '1', 'prizes': [{'kind': 'coins', 'amount': '500', 'days': 7.0}]},
            {'min': '2', 'max': 3.0, 'prizes': [{'kind': 'coins', 'amount': 20.0}, {'kind': 'ware', 'name': 'x', 'amount': 2.5, 'days': 'soon'}]},
            {'min': 1.5, 'prizes': [{'kind': 'coins', 'amount': 1}]},
          ],
        },
      });
      final r = p.forTab(1);
      expect(r.map((x) => [x.min, x.max]), [[1, 1], [2, 3]], reason: 'a first place that is not a whole number is not a range');
      expect(r[0].prizes.single.amount, 500);
      expect(r[0].prizes.single.days, 7);
      expect(r[1].prizes[0].amount, 20);
      expect(r[1].prizes[1].amount, isNull, reason: '2.5 coins is not an amount');
      expect(r[1].prizes[1].days, isNull);
    });

    test('anything that is not the expected shape is a board with no prize', () {
      for (final bad in <Object?>[null, 5, 'x', <String, dynamic>{}, {'schedules': 3}, {'schedules': {'daily': 'x'}}, {'schedules': {'daily': [5, {'min': 'a'}, {'min': 1, 'prizes': []}]}}]) {
        expect(RankPrizes.fromJson(bad).isEmpty, isTrue, reason: '$bad');
      }
    });
  });

  testWidgets('a board with prizes shows the cup, and the sheet lists the places with what they pay', (tester) async {
    server.prizes['charm'] = _answer(daily: [_range(1, 1, [_coins(500)]), _range(2, 3, [_coins(100)])]);
    await open(tester, 2);
    expect(_button, findsOneWidget);

    await tester.tap(_button);
    await _settle(tester);
    expect(find.text('#1'), findsOneWidget);
    expect(find.text('#2 - #3'), findsOneWidget);
    expect(find.text('500'), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
  });

  testWidgets('the sheet follows the period that is open: the week tab shows the weekly prizes, the hourly one the daily', (tester) async {
    server.prizes['charm'] = _answer(daily: [_range(1, 1, [_coins(500)])], weekly: [_range(1, 1, [_coins(7000)])]);
    await open(tester, 2);

    await tester.tap(_button);
    await _settle(tester);
    expect(find.text('500'), findsOneWidget, reason: 'the first inner tab is the hour: the day\'s prizes');
    expect(find.text('7000'), findsNothing);
    await tester.tapAt(const Offset(200, 20)); // the barrier closes the sheet
    await _settle(tester);

    await tester.tap(find.text('Weekly').first);
    await _settle(tester);
    await tester.tap(_button);
    await _settle(tester);
    expect(find.text('7000'), findsOneWidget);
    expect(find.text('500'), findsNothing);
  });

  testWidgets('a server without the feature (404) shows no cup', (tester) async {
    await open(tester, 2);
    expect(_button, findsNothing);
  });

  testWidgets('a failure that may pass is not kept as "no prize": the board is asked again when it is opened again, and then the cup shows', (tester) async {
    server.prizes['charm'] = _answer(daily: [_range(1, 1, [_coins(500)])]);
    server.prizesDown = true;
    await open(tester, 2);
    expect(_button, findsNothing, reason: 'the server is down: nothing to show yet');

    server.prizesDown = false;
    await tester.tap(find.text('Wealth').first);
    await _settle(tester);
    await tester.tap(find.text('Charm').first);
    await _settle(tester);
    expect(_button, findsOneWidget, reason: 'asked again, and answered');
  });

  testWidgets('a 404 is an answer: it is not asked again', (tester) async {
    await open(tester, 2);
    await tester.tap(find.text('Wealth').first);
    await _settle(tester);
    await tester.tap(find.text('Charm').first);
    await _settle(tester);
    final asked = [for (final r in server.requests) if (r.path.endsWith('/ranking/prizes')) r.queryParameters['board']];
    expect(asked.where((b) => b == 'charm').length, 1);
  });

  testWidgets('a board whose prizes are all empty shows no cup', (tester) async {
    server.prizes['charm'] = _answer();
    await open(tester, 2);
    expect(_button, findsNothing);
  });

  testWidgets('the cup is the open board\'s: it is on charm, not on wealth', (tester) async {
    server.prizes['charm'] = _answer(daily: [_range(1, 1, [_coins(500)])]);
    await open(tester, 1);
    expect(_button, findsNothing, reason: 'the wealth board has no prize');

    await tester.tap(find.text('Charm').first);
    await _settle(tester);
    expect(_button, findsOneWidget);
  });

  testWidgets('each board asks for its own prizes, once, and only when it is open', (tester) async {
    server.prizes['wealth'] = _answer(daily: [_range(1, 1, [_coins(1)])]);
    server.prizes['charm'] = _answer(daily: [_range(1, 1, [_coins(2)])]);
    await open(tester, 1);
    List<Object?> asked() => [for (final r in server.requests) if (r.path.endsWith('/ranking/prizes')) r.queryParameters['board']];
    expect(asked(), ['wealth'], reason: 'the open board, and no other');

    await tester.tap(find.text('Charm').first);
    await _settle(tester);
    await tester.tap(find.text('Wealth').first);
    await _settle(tester);
    await tester.tap(find.text('Charm').first);
    await _settle(tester);
    expect(asked(), ['wealth', 'charm'], reason: 'asked once for each, not at every swipe');
  });
}
