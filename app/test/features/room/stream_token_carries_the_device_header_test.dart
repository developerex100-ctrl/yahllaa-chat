import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// THE DEVICE HEADER IS A PROTECTION, AND A PROTECTION THAT FALLS SILENTLY IS
/// WORSE THAN A FEATURE THAT FALLS LOUDLY.
///
/// The engine enforces one live session per (project, identity) by the DEVICE a
/// token was minted for. With no device id its decideClaim() returns
/// 'overwrite': the new token takes the session row and the old phone is NEVER
/// kicked off the media. Our own CheckLatestToken already answers 505 to the
/// superseded token, so that phone is locked out of the API while it keeps
/// publishing audio and video — the gap is in the media, not in the account.
///
/// The backend reads that device off the `X-Device-Token` REQUEST HEADER
/// (UtdStreamController::token), which one line in DioFactory's request
/// interceptor attaches to every call. Nothing in the app names /stream/token
/// as a special caller, so the entire protection rests on that single line —
/// in a file other work edits for unrelated reasons. Delete it and every mint
/// quietly degrades to identity-only enforcement: no error, no log, no failing
/// feature, nobody notices for months. This test is the alarm.
///
/// Read at the source, not through the client: DioFactory's baseUrl is a
/// compile-time --dart-define, so constructing it inside `flutter test` throws
/// on the empty default. A guard that only runs with extra build flags is a
/// guard that does not run.
void main() {
  const dioFactory = 'lib/src/core/network/dio_factory.dart';
  const tokenService = 'lib/src/features/room/engine/stream_token_service.dart';

  String read(String path) => File(path).readAsStringSync();

  /// Comments explain WHY a field is absent, so a prose mention of it must not
  /// read as the field being sent. Only code is evidence.
  String code(String path) => const LineSplitter()
      .convert(read(path))
      .where((line) => !line.trimLeft().startsWith('//'))
      .join(' ');

  test('every request carries the device header', () {
    final source = read(dioFactory);

    // Tolerant of formatting, strict about the two things that matter: the
    // header name the backend reads, and that the value is the cached device id
    // rather than something invented at the call site.
    final attaches = RegExp(
      r'''options\.headers\[\s*['"]X-Device-Token['"]\s*\]\s*=\s*[^;]*_cachedDeviceId''',
      dotAll: true,
    );

    expect(
      attaches.hasMatch(source),
      isTrue,
      reason: 'DioFactory must attach X-Device-Token from _cachedDeviceId on '
          'every request. Without it the backend mints with no device and the '
          'old phone keeps publishing audio and video after it was signed out.',
    );
  });

  test('it is attached by an interceptor, not by one remembered call site', () {
    final source = read(dioFactory);

    final interceptorBlock = RegExp(
      r'dio\.interceptors\.add\(\s*InterceptorsWrapper\(\s*onRequest:(.*?)onError:',
      dotAll: true,
    ).firstMatch(source);

    expect(
      interceptorBlock,
      isNotNull,
      reason: 'The request interceptor that carries the device header is gone.',
    );
    expect(
      interceptorBlock!.group(1)!.contains('X-Device-Token'),
      isTrue,
      reason: 'Moving the header out of onRequest and onto individual callers '
          'means the next caller added forgets it — and forgetting it is silent.',
    );
  });

  /// The companion half of the backend guard
  /// (StreamTokenDeviceIdTest::test_a_body_device_id_can_never_name_the_device).
  /// A body the caller controls separately from the header is exactly what turns
  /// the engine's cross-device kick into a weapon: name a victim's device and
  /// they are evicted from their own room.
  test('the token request body never names a device', () {
    final source = code(tokenService);

    expect(
      source.contains('device_id'),
      isFalse,
      reason: 'device_id belongs to the header only. Put it in the body and one '
          "caller can claim another user's device and evict them.",
    );
  });

  /// The three context fields the engine reads at mint time. The backend has
  /// accepted and forwarded them since the server-signed flow landed; the app
  /// filled only `os`, so three of the four arrived empty for months.
  test('the token request carries the device context the engine asks for', () {
    final source = code(tokenService);

    for (final field in ['device_model', 'os_version', 'app_version']) {
      expect(
        source.contains("'$field'"),
        isTrue,
        reason: '$field is read by the engine at mint time and validated by '
            'UtdStreamController::token — an empty one is a measurement we '
            'silently stopped taking.',
      );
    }
  });
}
