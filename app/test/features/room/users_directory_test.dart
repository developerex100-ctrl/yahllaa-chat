import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/room_core_repository.dart';
import 'package:general/src/features/room/engine/use_case/fetch_users_data_uc.dart';
import 'package:general/src/components/utd_stream/users_cache.dart';
import 'package:general/src/features/room/engine/users_directory.dart';
import 'package:general/src/core/entities/user_entity.dart';
import 'package:general/src/core/index.dart';
import 'package:hive/hive.dart';

class _Repo extends Fake implements RoomCoreRepository {
  final asked = <List<String>>[];
  bool fail = false;

  @override
  ResultFuture<BaseResponse<List<UserEntity>>> fetchUsersData({
    required List<String> userIds,
  }) async {
    asked.add(userIds);
    if (fail) return const Left(RequestCancelled());
    return Right(BaseResponse<List<UserEntity>>(
      success: true,
      message: '',
      data: [for (final id in userIds) UserEntity(id: int.parse(id), name: 'u$id')],
    ));
  }
}

/// app#360 card 4c: who is in a room (names, badges) is looked up by
/// room_core's users directory, for the audio room and the live stream alike.
void main() {
  late _Repo repo;

  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('ud').path));

  setUp(() async {
    repo = _Repo();
    await di.reset();
    di.registerFactory<FetchUsersDataUc>(() => FetchUsersDataUc(repo));
    for (final id in [501, 502, 503]) {
      await UsersCache().removeUser(id);
    }
  });

  test('a stranger is fetched once, then served from the device cache', () async {
    final first = await getUsersByIds([501]);
    expect(first[501]?.name, 'u501');
    expect(repo.asked, [
      ['501']
    ]);

    final second = await getUsersByIds([501]);
    expect(second[501]?.name, 'u501');
    expect(repo.asked.length, 1, reason: 'the second look-up is the cache');
  });

  test('only the people not yet known are asked for', () async {
    await getUsersByIds([501]);
    repo.asked.clear();

    final both = await getUsersByIds([501, 502]);

    expect(both.keys.toSet(), {501, 502});
    expect(repo.asked, [
      ['502']
    ]);
  });

  test('forceRefresh goes back to the backend for a cached person', () async {
    await getUsersByIds([503]);
    repo.asked.clear();

    await getUsersByIds([503], forceRefresh: true);

    expect(repo.asked, [
      ['503']
    ]);
  });

  test('a failing backend gives the people already known and no crash', () async {
    await getUsersByIds([501]);
    repo.fail = true;

    final r = await getUsersByIds([501, 502]);

    expect(r.keys.toSet(), {501});
  });

  test('the cache never keeps a user with an invalid id', () async {
    final r = await getUsersByIds([0]);
    expect(r[0]?.id, 0);
    expect(UsersCache().getUser(0), isNull);
  });
}
