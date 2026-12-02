// An admin grant lands on the server only. Coming back from the
// background onto Mine / the bag must publish WearChanged and re-read the user's
// data - once per return, not on every resume, and never twice inside 2 s.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/mall/wear_refresh_gate.dart';
import 'package:general/src/features/mall/wear_changed.dart';
import 'package:general/src/features/mall/active_shell_tab.dart';

void main() {
  late DateTime clock;
  late int userReads;
  late int signals;
  late bool onWearScreen;

  void listener() => signals++;

  setUp(() {
    WearRefreshGate.reset();
    clock = DateTime(2026, 10, 7, 6);
    userReads = 0;
    signals = 0;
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

  void background() {
    WearRefreshGate.onLifecycle(AppLifecycleState.inactive);
    WearRefreshGate.onLifecycle(AppLifecycleState.hidden);
    WearRefreshGate.onLifecycle(AppLifecycleState.paused);
  }

  void foreground() {
    WearRefreshGate.onLifecycle(AppLifecycleState.inactive);
    WearRefreshGate.onLifecycle(AppLifecycleState.resumed);
  }

  test('a return onto Mine/bag publishes the signal and re-reads the user once', () {
    background();
    foreground();
    expect(signals, 1);
    expect(userReads, 1);
  });

  test('resumed without having been in the background does nothing', () {
    WearRefreshGate.onLifecycle(AppLifecycleState.inactive);
    WearRefreshGate.onLifecycle(AppLifecycleState.resumed);
    WearRefreshGate.onLifecycle(AppLifecycleState.resumed);
    expect([signals, userReads], [0, 0]);
  });

  test('a return onto another screen does nothing, and is not saved for later', () {
    onWearScreen = false;
    background();
    foreground();
    expect([signals, userReads], [0, 0]);

    onWearScreen = true;
    foreground();
    expect([signals, userReads], [0, 0], reason: 'one return = one chance');
  });

  test('returns closer than 2 s fold into one; a later one fires again', () {
    background();
    foreground();
    clock = clock.add(const Duration(milliseconds: 1500));
    background();
    foreground();
    expect([signals, userReads], [1, 1]);

    clock = clock.add(const Duration(milliseconds: 600));
    background();
    foreground();
    expect([signals, userReads], [2, 2]);
  });

  test('request() applies the same debounce to any other source', () {
    expect(WearRefreshGate.request(), isTrue);
    expect(WearRefreshGate.request(), isFalse);
    clock = clock.add(WearRefreshGate.debounce);
    expect(WearRefreshGate.request(), isTrue);
    expect([signals, userReads], [2, 2]);
  });

  test('unwired gate does not throw', () {
    WearRefreshGate.refreshUser = null;
    WearRefreshGate.wearSurfaceVisible = null;
    background();
    foreground();
    expect(WearRefreshGate.request(), isTrue);
    expect(userReads, 0);
  });
  // Live bug (emulator, build 74): logging in calls the session reset, which
  // wiped the start-up wiring, so no grant after a login was ever refreshed.
  test('a new session keeps the wiring and drops only the stale state', () {
    background();
    WearRefreshGate.resetSession();
    foreground();
    expect(userReads, 0, reason: 'the away flag belongs to the old session');

    onWearScreen = false;
    WearRefreshGate.requestFromPush();
    expect(WearRefreshGate.pending, isTrue);
    WearRefreshGate.resetSession();
    expect(WearRefreshGate.pending, isFalse);

    onWearScreen = true;
    background();
    foreground();
    expect([signals, userReads], [1, 1]);
  });

  // Both shells publish the current tab id; the profile is found by id, not
  // by a place that moves with the panel's switches.
  test('profile tab is found for either shell', () {
    expect(ActiveShellTab.isProfile('profile'), isTrue);
    expect(ActiveShellTab.isProfile('home'), isFalse);
    expect(ActiveShellTab.isProfile(null), isFalse);
  });

}
