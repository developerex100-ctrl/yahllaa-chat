import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/presentation/ended_session_guard.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart'
    show UTDConnectionState;

/// The guard's veto (`mayClose`) is only worth anything if the audio wiring
/// hands it the controller's `isMinimizing`: `leave()` dismisses the
/// process-wide minimize overlay, so a late close of the OLD room must not run
/// while the user has the NEW room minimized. A mutation that dropped the veto
/// from the wiring passed every other test; this is the one that catches it.
class _FakeSession implements AudioSessionHandle {
  final ValueNotifier<UTDConnectionState> state =
      ValueNotifier(UTDConnectionState.connecting);
  int leaves = 0;
  bool? recovery;
  @override
  bool isMinimizing = false;

  @override
  ValueListenable<UTDConnectionState> get connectionState => state;
  @override
  Future<void> leave() async => leaves++;
  @override
  void stopRecovery() => recovery = false;
}

void main() {
  test('endAudioSession turns recovery off and leaves once', () async {
    final s = _FakeSession();
    await endAudioSession(s, watch: const Duration(seconds: 5));
    expect(s.recovery, isFalse);
    expect(s.leaves, 1);
  });

  test('a late connect is closed again while no room is minimized', () async {
    final s = _FakeSession();
    await endAudioSession(s, watch: const Duration(seconds: 5));
    s.state.value = UTDConnectionState.connected;
    await Future<void>.delayed(Duration.zero);
    expect(s.leaves, 2);
  });

  test('a late connect is NOT closed while some room is minimized', () async {
    final s = _FakeSession();
    await endAudioSession(s, watch: const Duration(seconds: 5));
    s.isMinimizing = true; // the user minimized the next room meanwhile
    s.state.value = UTDConnectionState.connected;
    await Future<void>.delayed(Duration.zero);
    expect(s.leaves, 1, reason: 'leave() would dismiss that overlay');

    s.isMinimizing = false;
    s.state.value = UTDConnectionState.disconnected;
    s.state.value = UTDConnectionState.connected;
    await Future<void>.delayed(Duration.zero);
    expect(s.leaves, 2, reason: 'the veto is read at close time, not cached');
  });
}
