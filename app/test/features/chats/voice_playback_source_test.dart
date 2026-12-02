import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/text_field_bloc/text_field__bloc.dart';
import 'package:general/src/features/messages/presentation/messages/view/widgets/voice_playback_source.dart';

void main() {
  const url = 'https://storage.example/voice/a.m4a';

  test('a note the cache already holds is played from disk with no download', () async {
    var fetches = 0;
    final source = VoicePlaybackSource(
      cached: (_) => File('/cache/a.m4a'),
      fetch: (_) async {
        fetches++;
        return File('/downloaded/a.m4a');
      },
    );

    expect(await source.resolve(url), '/cache/a.m4a');
    expect(fetches, 0);
  });

  test('a note that is not on the device is fetched through the shared cache, which joins readers of one url', () async {
    var fetches = 0;
    final source = VoicePlaybackSource(
      cached: (_) => null,
      fetch: (_) async {
        fetches++;
        return File('/downloaded/a.m4a');
      },
    );

    source.warm(url);
    expect(await source.resolve(url), '/downloaded/a.m4a');
    expect(fetches, 2);
  });

  test('a failed download answers null so the player shows the retry and does not wait', () async {
    final source = VoicePlaybackSource(cached: (_) => null, fetch: (_) async => null);

    expect(await source.resolve(url), isNull);
  });

  test('warming a note that fails to download throws nothing', () async {
    final source = VoicePlaybackSource(cached: (_) => null, fetch: (_) async => throw StateError('offline'));

    source.warm(url);
    await Future<void>.delayed(Duration.zero);
  });

  test('a voice note is recorded as speech: 22 kHz at 32 kbps', () {
    final recorder = newVoiceRecorder();

    expect(recorder.sampleRate, 22050);
    expect(recorder.bitRate, 32000);
  });
}
