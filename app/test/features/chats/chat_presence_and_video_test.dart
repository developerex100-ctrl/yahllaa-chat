
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/features/messages/chat_user_presence.dart';
import 'package:general/src/features/messages/domain/entities/user_status_entity.dart';
import 'package:general/src/features/messages/domain/usecases/online_user_uc.dart';

class _Uc extends Fake implements OnlineUserUC {
  int calls = 0;

  @override
  Future<Either<NetworkExceptions, UserStatusEntity>> call(params) async {
    calls++;
    return const Right(UserStatusEntity(online: 1, lastSeen: 'x'));
  }
}

void main() {
  test('presence: watchers share one bloc, the last release stops it', () async {
    final uc = _Uc();
    final p = ChatUserPresence(() => uc);
    final a = p.watch('5');
    final b = p.watch('5');
    expect(identical(a, b), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(a.value['loaded'], isTrue);
    expect(a.value['online'], isTrue);
    expect(uc.calls, 1);
    p.release('5');
    final c = p.watch('5');
    expect(identical(a, c), isTrue, reason: 'still one holder left + new one');
    p.release('5');
    p.release('5');
    expect(identical(p.watch('5'), a), isFalse,
        reason: 'after the last release a new watch starts fresh');
    p.release('5');
  });

}
