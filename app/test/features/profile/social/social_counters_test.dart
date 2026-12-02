import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/layout/notifications/system_messages_source.dart';
import 'package:general/src/features/profile/social/presentation/social_service.dart' show SocialTab;
import 'package:general/src/features/profile/social/social_counters.dart';
import 'package:general/src/features/profile/social/social_unread_counter.dart';

class _Bloc extends FetchUserDataBloc {
  _Bloc() : super(_F1(), _F2());
  final added = <Object>[];
  @override
  void add(event) => added.add(event);
}

class _Inbox extends Fake implements SystemMessagesSource {
  final loads = <bool>[];
  @override
  void load({bool showLoading = true}) => loads.add(showLoading);
}

class _F1 extends Fake implements FetchMyDataUseCase {}

class _F2 extends Fake implements FetchUserDataUseCase {}

void main() {
  late _Bloc bloc;

  setUp(() {
    const MyDataModel().clearInstance();
    MyDataModel.fromJson(const {
      'id': 1,
      'unread_counter': {'followeds': 2, 'followers': 6, 'friend': 1, 'visitor': 4},
    });
    bloc = _Bloc();
    GetIt.instance.registerSingleton<FetchUserDataBloc>(bloc);
  });

  tearDown(() async {
    SystemMessagesSources.clear();
    await GetIt.instance.reset();
    const MyDataModel().clearInstance();
  });

  test('a realtime counter event raises that counter and publishes the held user', () {
    SocialCounters.handleIndividual({'type': 'follow'});
    expect(unreadCounterField.of(MyDataModel.getInstance().extras)!.count('followeds'), 3);
    final e = bloc.added.single as UpdateLocalDataEvent;
    expect(unreadCounterField.of(e.userEntity.extras)!.count('followeds'), 3);
    expect(unreadCounterField.of(MyDataModel.getInstance().extras)!.count('followers'), 6, reason: 'a follow of me is not a follow I made');
  });

  test('reading a list clears only its counter', () {
    SocialCounters.readVisitors();
    final c = unreadCounterField.of(MyDataModel.getInstance().extras)!;
    expect(c.count('visitor'), 0);
    expect(c.count('followeds'), 2);
    expect(c.count('friend'), 1);
    expect(bloc.added.single, isA<UpdateLocalDataEvent>());
  });

  test('opening the followers list clears the new followers, the list of the people I follow clears the follows I made', () {
    SocialCounters.read(SocialTab.followers);
    var c = unreadCounterField.of(MyDataModel.getInstance().extras)!;
    expect(c.count('followeds'), 0);
    expect(c.count('followers'), 6);

    SocialCounters.read(SocialTab.following);
    c = unreadCounterField.of(MyDataModel.getInstance().extras)!;
    expect(c.count('followers'), 0);
    expect(c.count('friend'), 1);
  });

  test('an unknown type or a payload that is not a map changes nothing, and the type the server no longer sends is one of them', () {
    SocialCounters.handleIndividual({'type': 'nope'});
    SocialCounters.handleIndividual({'type': 'follower'});
    SocialCounters.handleIndividual('garbage');
    expect(unreadCounterField.of(MyDataModel.getInstance().extras)!.count('followers'), 6);
    expect(bloc.added, isEmpty);
  });

  test('a friend request row of the bell settled somewhere else makes the open inbox read again, quietly; any other bell event does not', () {
    final inbox = _Inbox();
    SystemMessagesSources.provide(inbox);

    SocialCounters.handleIndividual({'type': 'official-messages', 'counter': 1});
    SocialCounters.handleIndividual({'type': 'official-messages', 'counter': 0, 'updated': true, 'official_message_id': 4});
    expect(inbox.loads, isEmpty, reason: 'a new or repeated row is not a settled one');

    SocialCounters.handleIndividual({'type': 'official-messages', 'counter': 0, 'removed': true, 'settled': true, 'official_message_id': 4});
    SocialCounters.handleIndividual({'type': 'official-messages', 'counter': 0, 'updated': true, 'settled': true, 'official_message_id': 5});
    expect(inbox.loads, [false, false]);
  });
}
