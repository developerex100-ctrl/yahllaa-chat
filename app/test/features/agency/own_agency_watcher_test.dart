import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/agency_manager_screen/view/own_agency_watcher.dart';

void main() {
  late StreamController<int> profile;
  late String? agency;
  late bool alive;
  late int arrived;

  OwnAgencyWatcher make() => OwnAgencyWatcher(
        stream: profile.stream,
        ownAgencyId: () => agency,
        onArrived: () => arrived++,
        isAlive: () => alive,
      );

  setUp(() {
    profile = StreamController<int>.broadcast();
    agency = null;
    alive = true;
    arrived = 0;
  });
  tearDown(() => profile.close());

  test('with the agency already in the profile it waits for nothing', () {
    agency = '14';
    final w = make()..start();
    expect(w.isWaiting, isFalse);
    expect(profile.hasListener, isFalse);
    expect(arrived, 0);
  });

  test('a profile answer without an agency does not fire', () async {
    final w = make()..start();
    profile.add(1);
    await Future<void>.delayed(Duration.zero);
    expect(arrived, 0);
    expect(w.isWaiting, isTrue);
    w.dispose();
  });

  test('the agency arrives: fires once with it, and the subscription is gone',
      () async {
    final w = make()..start();
    expect(profile.hasListener, isTrue);

    agency = '14';
    profile.add(2);
    await Future<void>.delayed(Duration.zero);
    profile.add(3);
    await Future<void>.delayed(Duration.zero);

    expect(arrived, 1);
    expect(w.isWaiting, isFalse);
    expect(profile.hasListener, isFalse);
  });

  test('closing the screen before the agency arrives drops the subscription',
      () async {
    final w = make()..start();
    expect(profile.hasListener, isTrue);

    w.dispose();
    expect(profile.hasListener, isFalse);

    agency = '14';
    profile.add(2);
    await Future<void>.delayed(Duration.zero);
    expect(arrived, 0);
  });

  test('an unmounted screen is not loaded even if the agency arrives', () async {
    final w = make()..start();
    alive = false;
    agency = '14';
    profile.add(2);
    await Future<void>.delayed(Duration.zero);
    expect(arrived, 0);
    w.dispose();
  });

  test('starting twice does not stack subscriptions', () {
    final w = make()..start();
    w.start();
    w.dispose();
    expect(profile.hasListener, isFalse);
  });

  test('the screen disposes its watcher (source read)', () {
    final s = File(
            'lib/src/features/agency/presentation/host_agency/view/component/agency_manager_screen/view/agency_manager_screen.dart')
        .readAsStringSync();
    expect(s, contains('_ownAgencyWatcher.dispose();'));
    expect(s, contains('_ownAgencyWatcher.start();'));
  });
}
