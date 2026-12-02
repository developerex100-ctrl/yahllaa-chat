import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/stream_config.dart';
import 'package:general/src/core/base/remote_settings_listeners.dart';
import 'package:get_it/get_it.dart';

void main() {
  tearDown(() {
    RemoteSettings.clear();
    StreamConfig.appId = null;
    StreamConfig.host = null;
  });

  test('every listener gets the answer, and one that throws does not stop the rest', () {
    final seen = <String>[];
    RemoteSettings.listen((json) => throw StateError('bad key'));
    RemoteSettings.listen((json) => seen.add('${json['k']}'));
    RemoteSettings.apply({'k': 'v'});
    expect(seen, ['v']);
  });

  test('the same listener registered twice runs once', () {
    var n = 0;
    void l(Map<String, dynamic> json) => n++;
    RemoteSettings.listen(l);
    RemoteSettings.listen(l);
    RemoteSettings.apply({});
    expect(n, 1);
  });

  test('the room listens to the stream credentials; without it nobody does', () {
    RemoteSettings.apply({'utd_stream_app_id': 'ignored'});
    expect(StreamConfig.appId, isNull);

    RemoteSettings.listen(StreamConfig.applyFromSettings);
    RemoteSettings.apply({
      'utd_stream_app_id': 'id1',
      'utd_stream_app_secret': 'legacy-key', // an old setting: the room keeps no key
      'utd_stream_host': 'https://stream.example',
    });
    expect(StreamConfig.effectiveAppId, 'id1');
    expect(StreamConfig.host, 'https://stream.example');
  });

  test('an empty value never blanks what is already set', () {
    StreamConfig.appId = 'keep';
    StreamConfig.applyFromSettings({'utd_stream_app_id': ''});
    expect(StreamConfig.effectiveAppId, 'keep');
  });
}
