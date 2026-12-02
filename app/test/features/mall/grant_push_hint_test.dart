// The grant push carries data.data = JSON string with kind=grant.
// Only that kind asks the wear gate for a refresh; old payloads are ignored
// and a corrupt one must never throw.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/push_kinds.dart';
import 'package:general/src/core/services/notification/notification_service.dart';
import 'package:general/src/features/mall/mall_module.dart';
import 'package:general/src/features/mall/wear_refresh_gate.dart';
import 'package:general/src/features/mall/wear_changed.dart';

void main() {
  late int signals;
  late int userReads;
  late bool onWearScreen;
  late DateTime clock;
  void listener() => signals++;

  setUp(() {
    PushKinds.clear();
    PushKinds.collect([MallModule()]);
    WearRefreshGate.reset();
    clock = DateTime(2026, 10, 7, 7);
    signals = 0;
    userReads = 0;
    onWearScreen = true;
    WearRefreshGate.now = () => clock;
    WearRefreshGate.refreshUser = () => userReads++;
    WearRefreshGate.wearSurfaceVisible = () => onWearScreen;
    WearChanged.changed.addListener(listener);
  });
  tearDown(() {
    WearChanged.changed.removeListener(listener);
    WearRefreshGate.reset();
  });

  Map<String, dynamic> grant([Map<String, dynamic>? extra]) => {
        'data': jsonEncode(
            {'kind': 'grant', 'ware_type': 12, 'pack_id': 5, ...?extra}),
      };

  test('kind=grant on Mine/bag refreshes now', () {
    expect(NotificationService.handlePushKind(grant()), isTrue);
    expect([signals, userReads], [1, 1]);
  });

  test('without kind=grant nothing happens', () {
    for (final d in <Map<String, dynamic>>[
      {},
      {'data': ''},
      {'data': jsonEncode({'ware_type': 12})},
      {'data': jsonEncode({'kind': 'gift'})},
      {'data': jsonEncode([1, 2])},
      {'data': 5},
    ]) {
      expect(NotificationService.handlePushKind(d), isFalse, reason: '$d');
    }
    expect([signals, userReads, WearRefreshGate.pending], [0, 0, false]);
  });

  test('corrupt JSON does not throw and does not refresh', () {
    expect(
        NotificationService.handlePushKind({'data': '{not json'}), isFalse);
    expect([signals, userReads], [0, 0]);
  });

  test('on another screen the grant stays pending until Mine/bag is entered',
      () {
    onWearScreen = false;
    NotificationService.handlePushKind(grant());
    expect([signals, userReads, WearRefreshGate.pending], [0, 0, true]);

    WearRefreshGate.onSurfaceMaybeEntered();
    expect([signals, userReads], [0, 0], reason: 'still elsewhere');

    onWearScreen = true;
    WearRefreshGate.onSurfaceMaybeEntered();
    expect([signals, userReads, WearRefreshGate.pending], [1, 1, false]);

    WearRefreshGate.onSurfaceMaybeEntered();
    expect([signals, userReads], [1, 1], reason: 'flag was cleared');
  });
}
