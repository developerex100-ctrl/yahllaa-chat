import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/public_id.dart';
import 'package:general/src/core/base/user_fields.dart';
import 'package:general/src/core/entities/user_entity.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/chats/data/contact_discovery_service.dart';
import 'package:general/src/features/chats/presentation/chats/view/chat_friend_picker_screen.dart';
import 'package:general/src/features/chats/chat_strings.dart';
import 'package:general/src/features/user_search/data/model/search_model.dart';
import 'package:general/src/features/user_search/domain/search_parameter.dart';
import 'package:general/src/features/user_search/domain/use_case/search_use_case.dart';

class _Search extends Fake implements SearchUseCase {
  final List<String> asked = [];
  List<UserEntity> answer = const [];
  bool fails = false;

  @override
  ResultFuture<BaseResponse<SearchModel>> call(SearchParameter params) async {
    asked.add(params.keyWord);
    if (fails) return Left(NetworkExceptions.getDioException(Exception('down')));
    return Right(BaseResponse(success: true, message: '', data: SearchModel(users: answer)));
  }
}

class _Contacts extends Fake implements ContactDiscoveryService {
  int sweeps = 0;

  @override
  Future<ContactDiscoveryResult> discover({void Function(double progress)? onProgress}) async {
    sweeps++;
    throw const ContactsDiscoveryException(ContactsFailure.timeout);
  }
}

UserEntity _user(int id, String name) => UserEntity(id: id, name: name);

void main() {
  late _Search search;
  late _Contacts contacts;

  setUp(() async {
    await di.reset();
    Places.clear();
    search = _Search();
    contacts = _Contacts();
    di.registerSingleton<SearchUseCase>(search);
    di.registerSingleton<ContactDiscoveryService>(contacts);
    Places.register(
      'social.friends',
      PlaceEntry(id: 'friends', feature: 'profile', data: {
        'feed': () => ValueNotifier<PeopleFeed>(PeopleFeed(people: [_user(1, 'Mona Friend')])),
        'loaded': () => true,
      }),
    );
  });

  tearDown(() async {
    Places.clear();
    await di.reset();
  });

  Future<void> open(WidgetTester tester, {Locale? locale}) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(locale: locale, home: const ChatFriendPickerScreen()),
    ));
    await tester.pump();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  testWidgets('a typed name finds people outside the friends; the friends come first and nobody shows twice', (tester) async {
    search.answer = [_user(1, 'Mona Friend'), _user(2, 'Mona Stranger')];
    await open(tester);
    await type(tester, 'Mona');

    expect(search.asked, ['Mona']);
    expect(find.text('Mona Friend'), findsOneWidget, reason: 'the friend the search also returned is not listed twice');
    expect(find.text('Mona Stranger'), findsOneWidget);
    expect(tester.getTopLeft(find.text(ChatStrings.friendsOnApp)).dy, lessThan(tester.getTopLeft(find.text(ChatStrings.peopleOnApp)).dy));
    expect(tester.getTopLeft(find.text('Mona Friend')).dy, lessThan(tester.getTopLeft(find.text('Mona Stranger')).dy));
  });

  testWidgets('a person who set no name is listed as "user #<ID>" (the label is the same English words in every language), never as a blank row', (tester) async {
    search.answer = [const UserEntity(id: 9759922), const UserEntity(id: 7, name: '  ')];
    await open(tester);
    await type(tester, '9759922');

    expect(find.text('user #9759922'), findsOneWidget);
    expect(find.text('user #7'), findsOneWidget);
  });

  testWidgets('with a public ID the number is that ID, not the account id', (tester) async {
    Places.register(
      publicIdPlace,
      PlaceEntry(id: 'uid', feature: 'profile', data: {
        'identity': (UserExtras e) => e.text('uid'),
        'shown': (UserExtras e) => e.text('uid'),
      }),
    );
    search.answer = [const UserEntity(id: 7, extras: UserExtras({'uid': '3141592'}))];
    await open(tester);
    await type(tester, '3141592');

    expect(find.text('user #3141592'), findsOneWidget);
    expect(find.text('user #7'), findsNothing);
  });

  testWidgets('a search that fails says so and the retry button asks again, it is not "no results"', (tester) async {
    search.fails = true;
    await open(tester);
    await type(tester, 'Mona');

    expect(find.text(ChatStrings.searchFailed), findsOneWidget);
    expect(find.text(ChatStrings.noContactsMatch), findsNothing);

    search.fails = false;
    search.answer = [_user(2, 'Mona Stranger')];
    await tester.tap(find.text(ChatStrings.tryAgain));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.text('Mona Stranger'), findsOneWidget);
    expect(find.text(ChatStrings.searchFailed), findsNothing);
  });

  testWidgets('one letter does not search the server', (tester) async {
    search.answer = [_user(2, 'Mona Stranger')];
    await open(tester);
    await type(tester, 'M');

    expect(search.asked, isEmpty);
    expect(find.text('Mona Stranger'), findsNothing);
  });

  testWidgets('a failed contacts sweep says why and the retry button sweeps again', (tester) async {
    await open(tester);
    await tester.tap(find.text(ChatStrings.inviteFromContacts));
    await tester.pump();
    await tester.pump();

    expect(contacts.sweeps, 1);
    expect(find.text(ChatStrings.contactsTimeout), findsOneWidget);

    await tester.tap(find.text(ChatStrings.chatTryAgain));
    await tester.pump();
    await tester.pump();

    expect(contacts.sweeps, 2);
  });
}
