// Kit 4.0.3: takeSeat answers false when the user refused the microphone. The owner's own seat must not then ask for the microphone again
// (setMicrophoneEnabled(true) publishes, and the OS asks), and a taken seat still gets its microphone.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/presentation/owner_join_local.dart';

void main() {
  const quick = Duration(milliseconds: 10);

  test('the seat was not taken (the microphone was refused): the microphone is never enabled', () async {
    var mic = 0;
    final ok = await OwnerJoinLocal.takeSeatThenMic(() async => false, () async => mic++, micDelay: quick);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(ok, isFalse);
    expect(mic, 0);
  });

  test('the seat was taken: the microphone is enabled once, after the delay', () async {
    var mic = 0;
    final ok = await OwnerJoinLocal.takeSeatThenMic(() async => true, () async => mic++, micDelay: quick);
    expect(mic, 0, reason: 'after the delay, not at once');
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(ok, isTrue);
    expect(mic, 1);
  });
}
