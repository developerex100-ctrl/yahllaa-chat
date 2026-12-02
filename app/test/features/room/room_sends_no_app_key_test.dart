// The room's kit (4.0) holds no app key and mints nothing: the room's token comes from the app's own server (POST /stream/token, signed there with the
// server secret). Nothing of the room hands the kit an app key, asks it to mint, or falls back to a mint with a key.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/stream_config.dart';

void main() {
  /// The code of [file] without its comments.
  String code(File f) => f.readAsLinesSync().where((l) => !l.trimLeft().startsWith('//')).map((l) {
        final i = l.indexOf(' // ');
        return i < 0 ? l : l.substring(0, i);
      }).join('\n');

  final room = Directory('lib/src/features/room')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('no file of the room names an app key, a key header, a mint call or the key fallback', () {
    final banned = RegExp(r'\bappKey\b|effectiveAppKey|defaultAppKey|UTD_STREAM_APP_KEY|UTD_STREAM_APP_SECRET|X-App-Key|generateToken|allowAppKeyFallback|tokenBaseUrl');
    final hits = <String>[];
    for (final f in room) {
      for (final m in banned.allMatches(code(f))) {
        hits.add('${f.path.replaceAll(r'\', '/')}: ${m.group(0)}');
      }
    }
    expect(hits, isEmpty);
  });

  test('the room screen gives the kit a token provider that takes the kit request, and no key', () {
    final src = code(File('lib/src/features/room/presentation/room_screen.dart'));
    expect(src.contains('tokenProvider: (UTDTokenRequest request)'), isTrue);
    expect(src.contains('appId: StreamConfig.effectiveAppId'), isTrue);
  });

  test('the room keeps a project id and a host, no key, from the settings', () {
    StreamConfig.applyFromSettings({'utd_stream_app_id': 'p1', 'utd_stream_app_key': 'k', 'utd_stream_app_secret': 's', 'utd_stream_host': 'https://h.example'});
    expect(StreamConfig.effectiveAppId, 'p1');
    expect(StreamConfig.host, 'https://h.example');
    StreamConfig.appId = null;
    StreamConfig.host = null;
  });

  test('a banned user is answered with the final refusal, not with null', () {
    final src = code(File('lib/src/features/room/presentation/room_screen.dart'));
    expect(src.contains("throw const UTDTokenDeniedException('banned', 'banned')"), isTrue);
    expect(RegExp(r'return null;\s*\}\s*final data = result\.data').hasMatch(src), isFalse);
  });
}
