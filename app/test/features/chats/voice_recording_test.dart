// The voice composer of the chat (TextFieldBloc): press to record, lift to send, slide to cancel,
// slide up to lock, and every way the mic can fail ends in a notice the user sees.
//
// The real recorder cannot run under flutter test (its start is a platform call that only exists
// on a phone), so the bloc gets a recorder that answers the way the native side does: live,
// failing, or never answering (the plugin swallows an IllegalStateException without replying).

import 'dart:async';
import 'dart:io';

import 'package:audio_waveforms/audio_waveforms.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/utils/permission_request.dart';
import 'package:general/src/features/chats/common/voice_capture.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/text_field_bloc/text_field__bloc.dart';

enum _Native { live, fails, silent }

class _FakeRecorder extends RecorderController {
  _FakeRecorder(this.native, {this.onRecord});

  final _Native native;
  final void Function(String? path)? onRecord;
  bool started = false;
  bool disposedByBloc = false;
  Duration stopDelay = Duration.zero;
  bool stopSilent = false;
  bool pauseSilent = false;

  @override
  Future<void> record({
    String? path,
    AndroidEncoder? androidEncoder,
    AndroidOutputFormat? androidOutputFormat,
    IosEncoder? iosEncoder,
    int? sampleRate,
    int? bitRate,
    int? linearPCMBitDepth,
    bool linearPCMIsBigEndian = false,
    bool linearPCMIsFloat = false,
  }) async {
    switch (native) {
      case _Native.fails:
        throw 'Failed to start recording';
      case _Native.silent:
        await Completer<void>().future;
      case _Native.live:
        started = true;
        onRecord?.call(path);
    }
  }

  @override
  Future<String?> stop([bool callReset = true]) async {
    if (stopSilent) await Completer<void>().future;
    await Future<void>.delayed(stopDelay);
    started = false;
    return null;
  }

  @override
  Future<void> pause() async {
    if (pauseSilent) await Completer<void>().future;
  }

  @override
  void dispose() {
    disposedByBloc = true;
    super.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late List<_FakeRecorder> made;
  late List<_Native> script;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('voice_test');
    made = [];
    script = [_Native.live];
  });
  tearDown(() => dir.deleteSync(recursive: true));

  TextFieldBloc bloc({
    PermissionStatus status = PermissionStatus.granted,
    PermissionStatus ask = PermissionStatus.granted,
    bool writeFile = true,
    Completer<void>? gate,
    DateTime Function()? now,
    void Function(_FakeRecorder)? tune,
  }) {
    final b = TextFieldBloc(
      recorderFactory: () {
        final native = script.length > made.length ? script[made.length] : script.last;
        final r = _FakeRecorder(native, onRecord: (path) {
          if (writeFile && path != null) File(path).writeAsBytesSync(List.filled(64, 1));
        });
        tune?.call(r);
        made.add(r);
        return r;
      },
      micStatus: () async {
        await gate?.future;
        return status;
      },
      micAsk: () async => ask,
      tempDir: () async => dir,
      startTimeout: const Duration(milliseconds: 80),
      stopTimeout: const Duration(milliseconds: 80),
      now: now,
    );
    addTearDown(b.close);
    return b;
  }

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

  group('start', () {
    test('a live recorder: recording, counter from zero, a file path in the temp dir', () async {
      final b = bloc();
      b.startRecord();
      await b.stream.firstWhere((s) => s.isRecording);
      expect(b.state.voice!.path.startsWith(dir.path), isTrue);
      expect(b.state.voice!.path.endsWith('.m4a'), isTrue, reason: 'the recorder writes AAC in MP4: the name must say so, or the server reads it as mp3');
      expect(b.state.isLocked, isFalse);
      expect(made.single.started, isTrue);
    });

    test('mic denied: a notice, no recording, the recorder is never started', () async {
      final b = bloc(status: PermissionStatus.denied, ask: PermissionStatus.denied);
      b.startRecord();
      final s = await b.stream.firstWhere((s) => s.notice != null);
      expect(s.notice, RecordNotice.micDenied);
      expect(b.state.isRecording, isFalse);
      expect(made.single.started, isFalse);
    });

    test('mic denied for good: the notice that leads to the settings', () async {
      final b = bloc(status: PermissionStatus.permanentlyDenied, ask: PermissionStatus.permanentlyDenied);
      b.startRecord();
      final s = await b.stream.firstWhere((s) => s.notice != null);
      expect(s.notice, RecordNotice.micDeniedForever);
    });

    test('granted by the prompt of this very press: tell the user to press again, do not record', () async {
      final b = bloc(status: PermissionStatus.denied, ask: PermissionStatus.granted);
      b.startRecord();
      final s = await b.stream.firstWhere((s) => s.notice != null);
      expect(s.notice, RecordNotice.micEnabled);
      await settle();
      expect(b.state.isRecording, isFalse);
      expect(made.single.started, isFalse);
    });

    test('the native recorder fails: a visible notice (not a silent close) and a fresh recorder for the next press', () async {
      script = [_Native.fails, _Native.live];
      final b = bloc();
      b.startRecord();
      final s = await b.stream.firstWhere((s) => s.notice != null);
      expect(s.notice, RecordNotice.startFailed);
      expect(b.state.isRecording, isFalse);
      await settle();
      expect(made.length, 2, reason: 'the wedged recorder is replaced');
      expect(made.first.disposedByBloc, isTrue);
      expect(b.state.recordController, same(made.last));
      // and the next press works
      b.startRecord();
      await b.stream.firstWhere((s) => s.isRecording);
    });

    test('the native recorder never answers: the start times out into the same notice', () async {
      script = [_Native.silent, _Native.live];
      final b = bloc();
      b.startRecord();
      final s = await b.stream.firstWhere((s) => s.notice != null);
      expect(s.notice, RecordNotice.startFailed);
      expect(b.state.isRecording, isFalse);
    });

    test('lifting the finger before the recorder is live drops the recording', () async {
      final gate = Completer<void>();
      final b = bloc(gate: gate);
      b.startRecord();
      await Future<void>.delayed(Duration.zero);
      expect(await b.finishRecord(), isNull);
      gate.complete();
      final s = await b.stream.firstWhere((s) => s.notice != null);
      expect(s.notice, RecordNotice.tooShort);
      await settle();
      expect(b.state.isRecording, isFalse);
      expect(made.single.started, isFalse);
    });
  });

  group('finish, cancel, lock', () {
    test('a lock asked before the recorder is live is kept: it starts locked and the lifted finger does not lose it', () async {
      final gate = Completer<void>();
      final b = bloc(gate: gate);
      b.startRecord();
      await Future<void>.delayed(Duration.zero);
      b.lockRecord();
      await Future<void>.delayed(Duration.zero);
      gate.complete();
      await b.stream.firstWhere((s) => s.isRecording);
      expect(b.state.isLocked, isTrue);
    });

    test('finish after a second hands the file back and leaves the composer idle', () async {
      final b = bloc();
      b.startRecord();
      await b.stream.firstWhere((s) => s.isRecording);
      b.add(const TickCounter());
      await b.stream.firstWhere((s) => s.counter == 1);
      final file = b.state.voice!;
      final voice = await b.finishRecord();
      expect(voice, isNotNull);
      expect(voice!.file.path, file.path);
      expect(voice.seconds, 1);
      expect(await voice.file.exists(), isTrue);
      await settle();
      expect(b.state.isRecording, isFalse);
      expect(b.state.counter, 0);
    });

    test('a slip shorter than a second is dropped with a notice and its file deleted', () async {
      final b = bloc();
      b.startRecord();
      await b.stream.firstWhere((s) => s.isRecording);
      final file = b.state.voice!;
      expect(await b.finishRecord(), isNull);
      await settle();
      expect(b.state.notice, RecordNotice.tooShort);
      expect(b.state.isRecording, isFalse, reason: 'the notice must not bring back the recording');
      expect(await file.exists(), isFalse);
    });

    test('an empty file is never sent', () async {
      final b = bloc(writeFile: false);
      b.startRecord();
      await b.stream.firstWhere((s) => s.isRecording);
      b.add(const TickCounter());
      await b.stream.firstWhere((s) => s.counter == 1);
      expect(await b.finishRecord(), isNull);
    });

    test('slide to cancel: stops, resets and deletes the file', () async {
      final b = bloc();
      b.startRecord();
      await b.stream.firstWhere((s) => s.isRecording);
      final file = b.state.voice!;
      b.cancelRecord();
      await b.stream.firstWhere((s) => !s.isRecording);
      await settle();
      expect(made.single.started, isFalse);
      expect(await file.exists(), isFalse);
      expect(b.state.voice, isNull);
    });

    test('slide up locks a live recording, and only a live one', () async {
      final b = bloc();
      b.lockRecord();
      await settle();
      expect(b.state.isLocked, isFalse);
      b.startRecord();
      await b.stream.firstWhere((s) => s.isRecording);
      b.lockRecord();
      await b.stream.firstWhere((s) => s.isLocked);
      expect(b.state.isRecording, isTrue);
    });

    test('the cap finishes the recording by itself', () async {
      final b = bloc();
      b.startRecord();
      await b.stream.firstWhere((s) => s.isRecording);
      for (var i = 0; i < kMaxVoiceDurationSeconds; i++) {
        b.add(const TickCounter());
      }
      await b.stream.firstWhere((s) => !s.isRecording && s.counter == 0);
    });
  });

  group('reliability (1118)', () {
    test('a short sentence held 1.2 s (the recorder was live for 0.7 s of it, the tick never fired) is sent, not dropped', () async {
      var t = DateTime(2026, 11, 18, 12);
      final b = bloc(now: () => t);
      b.startRecord();
      await b.stream.firstWhere((s) => s.isRecording);
      t = t.add(const Duration(milliseconds: 700));
      expect(b.state.counter, 0);
      final voice = await b.finishRecord();
      expect(voice, isNotNull);
      expect(voice!.seconds, 1);
    });

    test('a real slip of 0.2 s is still dropped', () async {
      var t = DateTime(2026, 11, 18, 12);
      final b = bloc(now: () => t);
      b.startRecord();
      await b.stream.firstWhere((s) => s.isRecording);
      t = t.add(const Duration(milliseconds: 200));
      expect(await b.finishRecord(), isNull);
    });

    test('a stop that never answers ends in a notice, an idle composer and a fresh recorder: the next press records', () async {
      var first = true;
      final b = bloc(
        now: () => DateTime(2026, 11, 18, 12).add(first ? Duration.zero : const Duration(seconds: 5)),
        tune: (r) {
          r.stopSilent = first;
          first = false;
        },
      );
      b.startRecord();
      await b.stream.firstWhere((s) => s.isRecording);
      b.add(const TickCounter());
      await b.stream.firstWhere((s) => s.counter == 1);
      expect(await b.finishRecord().timeout(const Duration(seconds: 2)), isNull);
      await settle();
      expect(b.state.isRecording, isFalse);
      expect(b.state.notice, RecordNotice.startFailed);
      expect(made.length, 2);
      b.startRecord();
      await b.stream.firstWhere((s) => s.isRecording);
    });

    test('a press while the previous recording is still stopping waits for the stop and then records', () async {
      final b = bloc(tune: (r) => r.stopDelay = const Duration(milliseconds: 40));
      b.startRecord();
      await b.stream.firstWhere((s) => s.isRecording);
      b.add(const TickCounter());
      await b.stream.firstWhere((s) => s.counter == 1);
      final sending = b.finishRecord();
      b.startRecord();
      expect(await sending, isNotNull);
      for (var i = 0; i < 50 && !(b.state.isRecording && made.single.started); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(b.state.isRecording, isTrue);
      expect(made.single.started, isTrue);
    });

    test('a pause that never answers drops the recording with a notice instead of freezing it', () async {
      final b = bloc(tune: (r) => r.pauseSilent = true);
      b.startRecord();
      await b.stream.firstWhere((s) => s.isRecording);
      b.pauseOrResumeRecorder();
      final s = await b.stream.firstWhere((s) => s.notice != null);
      expect(s.notice, RecordNotice.startFailed);
      await settle();
      expect(b.state.isRecording, isFalse);
    });

    test('voiceSecondsOf: ticks win, half a second recorded counts as one, less is nothing', () {
      expect(voiceSecondsOf(counter: 3, recorded: Duration.zero), 3);
      expect(voiceSecondsOf(counter: 0, recorded: const Duration(milliseconds: 500)), 1);
      expect(voiceSecondsOf(counter: 0, recorded: const Duration(milliseconds: 499)), 0);
    });
  });
}
