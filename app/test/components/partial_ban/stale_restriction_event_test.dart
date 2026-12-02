import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/partial_ban/partial_ban.dart';
import 'package:general/src/core/index.dart';

Map<String, dynamic> _ban({String scope = 'account', String? restriction}) => {
      'scope': scope,
      'type': scope == 'restriction' ? 'restriction' : 'normal',
      'restriction': restriction,
      'reason': 'Abusing',
      'banned_at': '2026-10-04T14:51:41+00:00',
      'expires_at': null,
      'permanent': true,
      'support': null,
    };

Map<String, dynamic> _applied(int seq, String restriction) => {
      'type': 'restriction_applied',
      'seq': seq,
      'ban': _ban(scope: 'restriction', restriction: restriction),
    };

Map<String, dynamic> _lifted(int seq, {String? restriction}) => {
      'type': 'ban_lifted',
      'seq': seq,
      'scope': restriction == null ? 'account' : 'restriction',
      'restriction': restriction,
    };

void main() {
  setUp(() {
    BanService.clear();
    BanService.partialBan = PartialBan.handler;
    PartialBan.presentRestriction = (n) {};
    PartialBan.onRestricted('mic', () async {});
  });

  tearDown(BanService.clear);

  group('seq: a stale event never undoes a newer one', () {
    test('a late restriction_applied after a newer ban_lifted is ignored',
        () async {
      await BanService.onEvent(_applied(100, 'write'));
      expect(PartialBan.writeLocked.value, isTrue);
      await BanService.onEvent(_lifted(200, restriction: 'write'));
      expect(PartialBan.writeLocked.value, isFalse);

      // The older restriction_applied (seq 150) is delivered after the lift.
      await BanService.onEvent(_applied(150, 'write'));
      expect(PartialBan.writeLocked.value, isFalse,
          reason: 'seq 150 < 200: the lift stays');
      expect(BanService.lastSeq, 200);
    });

  });
}
