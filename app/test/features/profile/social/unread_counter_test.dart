import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/profile/social/social_unread_counter.dart';

void main() {
  test('the message counters are the app\'s own; every other counter is kept by the key the server sent it under', () {
    final c = UnreadCounterModel.fromJson(const {
      'system_message': 2,
      'comment': '3',
      'followers': 4,
      'bag': '5',
      'visitor': 'x',
      'nested': {'a': 1},
    });
    expect(c.count('system_message'), 2);
    expect(c.count('comment'), 3);
    expect(c.count('followers'), 4);
    expect(c.count('bag'), 5);
    expect(c.count('visitor'), 0, reason: 'not a number: not a count');
    expect(c.counts.keys, unorderedEquals(['system_message', 'comment', 'followers', 'bag']));
    expect(c.count('absent'), 0);
  });

}
