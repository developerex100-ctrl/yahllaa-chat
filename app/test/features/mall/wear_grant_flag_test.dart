import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/push_kinds.dart';
import 'package:general/src/features/mall/wear_grant_flag.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<int> consumeCount() async {
    var n = 0;
    await WearGrantFlag.consume(onGrant: () => n++);
    return n;
  }

  test('flag set by the background isolate => one request, then cleared',
      () async {
    await WearGrantFlag.write();
    expect(await consumeCount(), 1);
    expect(await consumeCount(), 0);
    expect((await SharedPreferences.getInstance()).containsKey(WearGrantFlag.key),
        isFalse);
  });

  test('flag of the previous account: new session clears it, nothing replayed',
      () async {
    await WearGrantFlag.write();
    await WearGrantFlag.clear(); // NotificationService.onSessionStarted
    expect(await consumeCount(), 0);
  });

  test('no flag => nothing', () async {
    expect(await consumeCount(), 0);
  });

  test('payload detection: the grant kind is the one this feature owns', () {
    expect(PushKinds.kindOf({'data': '{"kind":"grant"}'}), 'grant');
    expect(PushKinds.kindOf({'data': '{"kind":"chat"}'}), 'chat');
    expect(PushKinds.kindOf({}), isNull);
  });
}
