import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/agency/agency_withdrawal_door.dart';
import 'package:general/src/features/withdrawal/withdrawal_routes.dart';

/// The agency's wallets reach the withdrawal only through the withdrawal add-on (the place it fills). A build without it has no door.
void main() {
  setUp(() => Places.clearPlace('withdrawal.door'));
  tearDown(() => Places.clearPlace('withdrawal.door'));

  void install({required List<String> log}) => Places.register(
        'withdrawal.door',
        PlaceEntry(id: 'withdrawal', data: {'load': () async => log.add('load')}),
      );

  test('the door names the route the add-on registers', () {
    expect(AgencyWithdrawalDoor.route, WithdrawalRoutes.screen);
  });

  testWidgets('with no add-on the door is shut and pressing it does nothing', (tester) async {
    final pushed = <String?>[];
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        onGenerateRoute: (s) {
          pushed.add(s.name);
          return MaterialPageRoute(settings: s, builder: (_) => const SizedBox());
        },
        home: Builder(builder: (c) => TextButton(onPressed: () => AgencyWithdrawalDoor.go(c, kind: AgencyWithdrawalDoor.agencyKind), child: const Text('go'))),
      ),
    ));
    expect(AgencyWithdrawalDoor.open, isFalse);
    await tester.tap(find.text('go'));
    await tester.pump();
    expect(pushed, isEmpty);
  });

  testWidgets('with the add-on the door is open: it loads the kinds, then opens the withdrawal screen', (tester) async {
    final log = <String>[];
    install(log: log);
    final pushed = <String?>[];
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        onGenerateRoute: (s) {
          if (s.name != '/') log.add('push ${s.name} ${s.arguments}');
          pushed.add(s.name);
          return MaterialPageRoute(settings: s, builder: (_) => const SizedBox());
        },
        home: Builder(builder: (c) => TextButton(onPressed: () => AgencyWithdrawalDoor.go(c, kind: AgencyWithdrawalDoor.agencyKind), child: const Text('go'))),
      ),
    ));
    expect(AgencyWithdrawalDoor.open, isTrue);
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump();
    expect(log, ['load', 'push /withdrawal {kind: host_agency}']);
  });

  testWidgets('the door gives the name of the account when it has one, and the key alone when not', (tester) async {
    final log = <String>[];
    install(log: log);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        onGenerateRoute: (s) {
          if (s.name != '/') log.add('push ${s.arguments}');
          return MaterialPageRoute(settings: s, builder: (_) => const SizedBox());
        },
        home: Builder(
          builder: (c) => Column(children: [
            TextButton(onPressed: () => AgencyWithdrawalDoor.go(c, kind: AgencyWithdrawalDoor.agencyKind, label: 'Agency Wallet'), child: const Text('agency')),
            TextButton(onPressed: () => AgencyWithdrawalDoor.go(c, kind: AgencyWithdrawalDoor.hostKind), child: const Text('host')),
          ]),
        ),
      ),
    ));
    await tester.tap(find.text('agency'));
    await tester.pump();
    await tester.pump();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('host'));
    await tester.pump();
    await tester.pump();
    expect(log.where((l) => l.startsWith('push')), ['push {kind: host_agency, label: Agency Wallet}', 'push {kind: host}']);
  });

  testWidgets('two presses one after the other open one screen', (tester) async {
    final gate = Completer<void>();
    var free = false;
    final pushed = <String?>[];
    Places.register('withdrawal.door', PlaceEntry(id: 'withdrawal', data: {'load': () => free ? Future<void>.value() : gate.future}));
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        onGenerateRoute: (s) {
          if (s.name != '/') pushed.add(s.name);
          return MaterialPageRoute(settings: s, builder: (_) => const SizedBox());
        },
        home: Builder(builder: (c) => TextButton(onPressed: () => AgencyWithdrawalDoor.go(c, kind: AgencyWithdrawalDoor.hostKind), child: const Text('go'))),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.tap(find.text('go'));
    await tester.pump();
    gate.complete();
    await tester.pump();
    await tester.pump();
    expect(pushed, ['/withdrawal']);
    // and the door is free again afterwards
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    free = true;
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump();
    expect(pushed, ['/withdrawal', '/withdrawal']);
  });

  test('the kinds the door names are the server keys of the host and of the agency wallet', () {
    expect([AgencyWithdrawalDoor.hostKind, AgencyWithdrawalDoor.agencyKind], ['host', 'host_agency']);
  });
}
