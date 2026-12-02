import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/moment/domain/entities/moment_requests.dart';
import 'package:general/src/features/moment/domain/repository/base_moment_repository.dart';
import 'package:general/src/features/moment/domain/usecases/send_gift_moment_us.dart';
import 'package:general/src/features/moment/presentation/moment_gift_transport.dart';

class _Repo extends Fake implements BaseMomentRepository {
  final seen = <SendGiftMomentParameter>[];

  @override
  ResultFuture<String> sendGiftsMoment(SendGiftMomentParameter giftParameter) async {
    seen.add(giftParameter);
    return const Right('ok');
  }
}

/// The key a gift tap made rides to the moment's route: a repeat of the same request is the same key, a request without one still gets one.
void main() {
  late _Repo repo;
  const transport = MomentGiftTransport(placeId: '5', ownerId: '9');

  setUp(() {
    repo = _Repo();
    di.registerSingleton<SendGiftMomentUsGiftUC>(SendGiftMomentUsGiftUC(baseMomentRepository: repo));
  });

  tearDown(() async => di.reset());

  test('the key of the request is the key of the send, again on a repeat', () async {
    final request = {'count': '2', 'giftId': '7', 'isBag': false, 'idempotencyKey': 'tap-1'};
    await transport.send(request);
    await transport.send(request);

    expect(repo.seen.map((p) => p.idempotencyKey), ['tap-1', 'tap-1']);
  });

  test('a request that carries no key still sends one, and a new one each time', () async {
    await transport.send({'count': '2', 'giftId': '7', 'isBag': false});
    await transport.send({'count': '2', 'giftId': '7', 'isBag': false});

    expect(repo.seen[0].idempotencyKey, isNotEmpty);
    expect(repo.seen[1].idempotencyKey, isNot(repo.seen[0].idempotencyKey));
  });
}
