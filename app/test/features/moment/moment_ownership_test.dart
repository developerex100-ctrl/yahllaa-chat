// "Is this my moment?" is decided by the account's small id (users.id); the displayed uid can be a special id.

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/moment/data/models/moment_model.dart';
import 'package:general/src/features/moment/domain/moment_ownership.dart';

void main() {
  MomentModel moment({required int userId, required String uid}) => MomentModel.fromJson({
        'id': 1,
        'user_id': userId,
        'uid': uid,
        'moment': 'hi',
        'user_name': 'Omar',
      });

  test('the owner is recognised by users.id even when the displayed uid is different', () {
    final m = moment(userId: 42, uid: '7654321');
    expect(isMyMoment(m, 42), isTrue);
  });

  test('someone whose displayed uid equals the moment uid but whose users.id differs is not the owner', () {
    final m = moment(userId: 42, uid: '7654321');
    expect(isMyMoment(m, 99), isFalse);
  });

  test('a signed-out or unknown id owns nothing, even a moment with a missing user_id', () {
    expect(isMyMoment(moment(userId: 0, uid: '1'), 0), isFalse);
    expect(isMyMoment(moment(userId: 42, uid: '1'), null), isFalse);
  });
}
