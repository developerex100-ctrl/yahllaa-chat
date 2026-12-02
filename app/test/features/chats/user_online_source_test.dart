import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/realtime/realtime_link.dart';
import 'package:general/src/features/messages/domain/entities/user_status_entity.dart';
import 'package:general/src/features/messages/domain/usecases/online_user_uc.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/user_online/user_online_bloc.dart';

class _CountingStatus implements OnlineUserUC {
  int calls = 0;

  @override
  ResultFuture<UserStatusEntity> call(String params) async {
    calls++;
    return const Right(UserStatusEntity(online: 0, lastSeen: '2026-11-02T10:00:00Z'));
  }
}

/// "Online" in the conversation: with Pusher on it comes from the watchlist and presence and nothing asks the server on a timer;
/// with Pusher off the status is asked every ten seconds (here a few milliseconds).
void main() {
  const tick = Duration(milliseconds: 30);

  test('with Pusher on the watchlist says online and no poll runs', () async {
    final status = _CountingStatus();
    final watchlist = StreamController<WatchlistChange>.broadcast();
    final bloc = UserOnlineBloc(status, pusherOn: () => true, watchlist: () => watchlist.stream, pollEvery: tick);

    bloc.add(const UserOnlineEvent(userId: '7'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    watchlist.add(const WatchlistChange(userId: '9', online: true));
    watchlist.add(const WatchlistChange(userId: '7', online: true));
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(bloc.state.online, 1, reason: 'only the watched peer counts');
    expect(status.calls, 1, reason: 'one fetch for the last-seen time, then no timer');

    watchlist.add(const WatchlistChange(userId: '7', online: false));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(status.calls, 2, reason: 'going offline asks the last-seen time once');

    await bloc.close();
    await watchlist.close();
  });

  test('with Pusher off the status is polled while the conversation is open and stops after', () async {
    final status = _CountingStatus();
    final bloc = UserOnlineBloc(status, pusherOn: () => false, watchlist: () => const Stream.empty(), pollEvery: tick);

    bloc.add(const UserOnlineEvent(userId: '7'));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(status.calls, greaterThanOrEqualTo(4), reason: 'one fetch on open and one per tick');

    bloc.add(const StopUserPresenceEvent());
    await Future<void>.delayed(const Duration(milliseconds: 40));
    final after = status.calls;
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(status.calls, after, reason: 'closing the conversation stops the poll');

    await bloc.close();
  });
}
