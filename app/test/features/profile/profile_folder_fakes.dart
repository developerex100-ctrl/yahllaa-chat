// The two things the profile's own screens ask the container for since personal_data, uid and social became folders of the
// profile: the social service (follow, block, lists) and the countries bloc (the edit screen's country row). A test that draws
// those screens registers these after `GetIt.instance.reset()`.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/profile/personal_data/presentation/bloc/countries_bloc.dart';
import 'package:general/src/features/profile/social/follow_outcome.dart';
import 'package:general/src/features/profile/social/friend_requests/friend_requests_service.dart';
import 'package:general/src/features/profile/social/presentation/social_service.dart';
import 'package:general/src/core/entities/user_entity.dart';
import 'package:get_it/get_it.dart';

/// Records what the screens asked of the social folder and answers with [outcome].
class FakeSocialService extends Fake implements SocialService {
  FakeSocialService({this.outcome = const FollowOutcome.done()});

  FollowOutcome outcome;
  final List<String> followed = [];
  final List<String> unfollowed = [];
  final List<SocialTab> opened = [];
  final List<String> blockedIds = [];
  final List<String> personBlockedIds = [];
  int visitorsPreloaded = 0;
  String? blockError;

  @override
  Future<FollowOutcome> follow(String userId) async {
    followed.add(userId);
    return outcome;
  }

  @override
  Future<FollowOutcome> unfollow(String userId) async {
    unfollowed.add(userId);
    return outcome;
  }

  @override
  void openRelations(context, SocialTab tab) => opened.add(tab);

  final List<String> othersFollowingOpened = [];

  @override
  void openOthersFollowing(context, String userId) => othersFollowingOpened.add(userId);

  @override
  void preloadVisitors() => visitorsPreloaded++;

  @override
  Future<({String? error, String message})> block(String userId) async {
    blockedIds.add(userId);
    return (error: blockError, message: 'blocked');
  }

  @override
  void personBlocked(String userId) => personBlockedIds.add(userId);

  /// The blocked list: the people the server holds, the words a failed load answers with, and what was unblocked.
  List<UserEntity> blockedUsers = [];
  String? blockedError;
  String? unblockError;
  final List<String> unblockedIds = [];
  int blockedCalls = 0;
  int personUnblockedCount = 0;

  @override
  Future<({String? error, List<UserEntity> users})> blocked() async {
    blockedCalls++;
    return (error: blockedError, users: blockedError == null ? [...blockedUsers] : <UserEntity>[]);
  }

  @override
  Future<({String? error, String message})> unblock(String userId) async {
    unblockedIds.add(userId);
    if (unblockError == null) blockedUsers.removeWhere((u) => '${u.id}' == userId);
    return (error: unblockError, message: 'unblocked');
  }

  @override
  void personUnblocked() => personUnblockedCount++;

  /// The ids a block stands with, for [isBlocked].
  final Set<String> blockStands = {};

  @override
  Future<({String? error, bool blocked})> isBlocked(String userId) async => (error: null, blocked: blockStands.contains(userId));
}

/// Holds the state with each person in a notifier and records what the screens asked of the friend requests.
class FakeFriendRequests extends Fake implements FriendRequestsService {
  final Map<String, ValueNotifier<FriendRelation>> states = {};
  final List<String> calls = [];

  /// While set, an answer waits for it: the time the server takes.
  Future<void>? hold;

  void setState(String userId, FriendState state) => (states[userId] ??= ValueNotifier(FriendRelation.none)).value = FriendRelation(state, 5);

  @override
  ValueListenable<FriendRelation> relationOf(String userId) => states[userId] ??= ValueNotifier(FriendRelation.none);

  /// The people whose state was asked of the server again.
  final List<String> refreshed = [];
  int refreshedAll = 0;

  @override
  Future<FriendRelation> refresh(String userId) async {
    refreshed.add(userId);
    return relationOf(userId).value;
  }

  @override
  Future<void> refreshAll() async => refreshedAll++;

  @override
  Future<FriendOutcome> unfriend(String userId) async {
    calls.add('unfriend:$userId');
    setState(userId, FriendState.none);
    return (ok: true, error: null);
  }

  @override
  Future<FriendOutcome> send(String userId) async {
    calls.add('send:$userId');
    if (hold != null) await hold;
    return (ok: true, error: null);
  }

  @override
  Future<FriendOutcome> cancelTo(String userId) async {
    calls.add('cancel:$userId');
    return (ok: true, error: null);
  }

  @override
  Future<FriendOutcome> acceptFrom(String userId) async {
    calls.add('accept:$userId');
    return (ok: true, error: null);
  }

  @override
  Future<FriendOutcome> declineFrom(String userId) async {
    calls.add('decline:$userId');
    return (ok: true, error: null);
  }
}

/// A countries bloc that holds the empty state and ignores events.
class FakeCountriesBloc extends Fake implements CountriesBloc {
  @override
  CountriesState get state => const CountriesState();

  @override
  void add(CountriesEvent event) {}
}

/// Registers the fakes in the global container and returns the social one to read what was asked.
FakeSocialService registerProfileFolderFakes([FakeSocialService? social]) {
  final fake = social ?? FakeSocialService();
  // a test file that ran before in the same compile may have left its own registrations
  for (final unregister in [
    () => GetIt.instance.isRegistered<SocialService>() ? GetIt.instance.unregister<SocialService>() : null,
    () => GetIt.instance.isRegistered<CountriesBloc>() ? GetIt.instance.unregister<CountriesBloc>() : null,
    () => GetIt.instance.isRegistered<FriendRequestsService>() ? GetIt.instance.unregister<FriendRequestsService>() : null,
  ]) {
    unregister();
  }
  GetIt.instance.registerSingleton<SocialService>(fake);
  GetIt.instance.registerSingleton<CountriesBloc>(FakeCountriesBloc());
  GetIt.instance.registerSingleton<FriendRequestsService>(FakeFriendRequests());
  return fake;
}
