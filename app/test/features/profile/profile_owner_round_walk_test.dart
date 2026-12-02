import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show AppButton, AppCard, AppLanguage;
import 'package:general/src/features/profile/presentation/visitor_profile/widgets/visitor_action_bar.dart';
import 'package:general/src/features/profile/profile_default_cover.dart';
import 'package:general/src/core/widgets/public_id/public_id_view.dart';
import 'package:general/src/features/profile/profile_strings.dart';
import 'package:general/src/features/profile/profile_time.dart';
import 'package:general/src/features/profile/social/friend_requests/friend_requests_service.dart';
import 'package:general/src/features/profile/social/social_strings.dart';
import 'package:general/src/features/profile/social/social_time_since.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'profile_folder_fakes.dart';
import 'profile_walk_harness.dart';

/// The owner's round on the visited profile, walked on the screen itself: the action row, the ID, the default cover, the "joined" line,
/// the three dots, the last seen on the phone's clock.
void main() {
  setUp(() {
    walkSetUp();
    ProfileDefaultCover.keepOnDevice = false;
    ProfileDefaultCover.serverImageBuilder = (url) => SizedBox(key: ValueKey(url));
  });
  tearDown(() async {
    ProfileDefaultCover.reset();
    await walkTearDown();
  });

  PlaceEntry entry(String feature, Map<String, Object?> data) => PlaceEntry(id: feature, feature: feature, data: data);
  void withChat() => Places.register('chats.open', entry('chats', {'openConversation': (BuildContext c, Map<String, Object?> a) async {}}));
  FakeFriendRequests friends() => GetIt.instance<FriendRequestsService>() as FakeFriendRequests;

  List<Rect> rowOf(WidgetTester tester) => [
        for (final b in find.descendant(of: find.byType(VisitorActionBar), matching: find.byType(AppButton)).evaluate())
          tester.getRect(find.byWidget(b.widget)),
      ];

  group('the action row', () {
    testWidgets('chat and follow stand in one row, the same size, and the friend request takes the full row above', (tester) async {
      withChat();
      await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
      final rects = rowOf(tester);
      expect(rects, hasLength(3));
      expect(rects.map((r) => r.top.round()).toSet(), hasLength(2), reason: 'the request above, chat and follow in the row');
      final below = rects.where((r) => r.top.round() == rects.map((x) => x.top.round()).reduce((a, b) => a > b ? a : b)).toList();
      expect(below, hasLength(2));
      expect(below.map((r) => r.height.round()).toSet(), hasLength(1), reason: 'one height');
      expect(below.map((r) => r.width.round()).toSet(), hasLength(1), reason: 'one width');
      expect(below.first.height, 52, reason: 'the kit md size');
      expect(below.map((r) => r.left.round()).toSet(), hasLength(2), reason: 'side by side');
    });

    testWidgets('without the chat feature two buttons share the row, as big as each other', (tester) async {
      await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
      final rects = rowOf(tester);
      expect(rects, hasLength(2));
      expect(rects[0].top.round(), rects[1].top.round());
      expect(rects[0].height.round(), rects[1].height.round());
      expect(find.text(ProfileStrings.messageButton.tr()), findsNothing);
    });

    testWidgets('already friends: the request button is gone and the row is chat and follow', (tester) async {
      withChat();
      friends().setState('9', FriendState.friends);
      await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
      expect(rowOf(tester), hasLength(2));
    });

    testWidgets('he asked me: accept and decline sit in a row over chat and follow', (tester) async {
      withChat();
      friends().setState('9', FriendState.received);
      await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
      final rects = rowOf(tester);
      expect(rects, hasLength(4));
      expect(rects.map((r) => r.top.round()).toSet(), hasLength(2), reason: 'a row of two over a row of two');
      expect(rects.map((r) => r.height.round()).toSet(), hasLength(1));
    });
  });

  testWidgets('the ID has no gold strip behind it', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    expect(find.byType(PublicIdView), findsOneWidget);
    final strip = find.ancestor(
      of: find.byType(PublicIdView),
      matching: find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration! as BoxDecoration).color?.toARGB32() == const Color(0xFFFFBF00).withValues(alpha: 0.2).toARGB32()),
    );
    expect(strip, findsNothing);
  });

  group('the cover of a person with none', () {
    testWidgets("draws the picture that ships, and the admin's picture over it as soon as the settings carry one", (tester) async {
      await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
      expect(find.byType(ProfileDefaultCoverView), findsOneWidget);
      expect(find.byKey(const ValueKey('profile_default_cover_server')), findsNothing, reason: 'the server sent nothing');
      expect(find.byType(Image), findsWidgets, reason: 'the bundled picture is under it');

      ProfileDefaultCover.apply({'profile_default_cover': 'https://example.test/images/new-cover.jpg'});
      await tester.pump();
      expect(find.byKey(const ValueKey('profile_default_cover_server')), findsOneWidget, reason: 'a new picture with no update of the app');

      ProfileDefaultCover.apply({'profile_default_cover': ''});
      await tester.pump();
      expect(find.byKey(const ValueKey('profile_default_cover_server')), findsNothing, reason: 'the admin went back to the default');
    });

    test('the settings answer of a server that knows nothing of it changes nothing', () {
      ProfileDefaultCover.apply({'storage_url': 'x'});
      expect(ProfileDefaultCover.current(), '');
    });
  });

  group('the joined line', () {
    testWidgets('no bio: one quiet line, no card', (tester) async {
      await pumpWalk(tester, visitorOf(otherEmpty, mine: false), other: otherEmpty);
      expect(find.text(ProfileStrings.joinedOn.tr(namedArgs: {'date': '2026-02-03'})), findsOneWidget);
      expect(find.byType(AppCard), findsNothing);
    });

    testWidgets('with a bio: the card holds the bio and the date from the start edge', (tester) async {
      await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull, rtl: true);
      expect(find.byType(AppCard), findsOneWidget);
      final bio = tester.getTopRight(find.text('About Omar'));
      final joined = tester.getTopRight(find.text(ProfileStrings.joinedOn.tr(namedArgs: {'date': '2026-02-03'})));
      expect((bio.dx - joined.dx).abs(), lessThan(2), reason: 'both begin at the right edge in a right-to-left page');
    });
  });

  testWidgets('the three dots stand upright and open the kit sheet', (tester) async {
    await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
    expect(find.byIcon(Icons.more_horiz), findsNothing);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.block), findsOneWidget);
  });

  group("last seen on the phone's clock", () {
    setUpAll(() async => initializeDateFormatting('en'));

    test('a time with a zone is that instant; one with none is UTC', () {
      expect(ProfileTime.instant('2026-11-02T03:06:00+00:00'), DateTime.utc(2026, 11, 2, 3, 6));
      expect(ProfileTime.instant('2026-11-02T05:06:00+02:00'), DateTime.utc(2026, 11, 2, 3, 6));
      expect(ProfileTime.instant('2026-11-02 03:06:00'), DateTime.utc(2026, 11, 2, 3, 6));
      expect(ProfileTime.instant(''), isNull);
      expect(ProfileTime.instant(null), isNull);
      expect(ProfileTime.instant('not a time'), isNull);
    });

    test('Cairo (UTC+2) reads 5:06 AM for 03:06 UTC, New York (UTC-5) reads 10:06 PM the evening before', () {
      final at = DateTime.utc(2026, 11, 2, 3, 6);
      expect(ProfileTime.lastSeen(at, now: DateTime.utc(2026, 11, 2, 4), deviceOffset: const Duration(hours: 2)), '5:06 AM');
      expect(ProfileTime.lastSeen(at, now: DateTime.utc(2026, 11, 2, 14), deviceOffset: const Duration(hours: -5)), 'Yesterday 10:06 PM');
    });

    test('not today: the day is there, not only the hour', () {
      final at = DateTime.utc(2026, 10, 30, 3, 6);
      expect(ProfileTime.lastSeen(at, now: DateTime.utc(2026, 11, 2, 4), deviceOffset: const Duration(hours: 2)), '2026/10/30 5:06 AM');
      expect(ProfileTime.lastSeen(DateTime.utc(2026, 11, 1, 3, 6), now: DateTime.utc(2026, 11, 2, 4), deviceOffset: const Duration(hours: 2)), 'Yesterday 5:06 AM');
    });

    test("a day changes on the phone's clock, not on the server's", () {
      final at = DateTime.utc(2026, 11, 1, 23, 30);
      expect(ProfileTime.lastSeen(at, now: DateTime.utc(2026, 11, 2, 6), deviceOffset: const Duration(hours: 2)), '1:30 AM');
      expect(ProfileTime.lastSeen(at, now: DateTime.utc(2026, 11, 2, 6), deviceOffset: Duration.zero), 'Yesterday 11:30 PM');
    });

    test("the default reads the phone's own zone (toLocal)", () {
      final at = DateTime.now().toUtc().subtract(const Duration(minutes: 5));
      final local = at.toLocal();
      final today = DateTime.now();
      final sameDay = local.year == today.year && local.month == today.month && local.day == today.day;
      if (sameDay) expect(ProfileTime.lastSeen(at), DateFormat('h:mm a', AppLanguage.code).format(local));
    });

    test("the visitors list time is read as the server wrote it, in the phone's own zone already", () {
      final now = DateTime(2026, 11, 2, 12);
      expect(timeDifference('2026-11-02 11:55:00', now: now), contains('5'));
      expect(timeDifference('', now: now), '');
    });

    testWidgets('the header shows it', (tester) async {
      final seen = DateTime.now().toUtc().subtract(const Duration(minutes: 20));
      final local = seen.toLocal();
      final today = DateTime.now();
      final sameDay = local.year == today.year && local.month == today.month && local.day == today.day;
      final status = ValueNotifier<Map<String, Object?>>({'online': false, 'lastSeen': seen.toIso8601String(), 'loaded': true});
      Places.register('chats.presence', entry('chats', {
        'watch': (String id) => status,
        'release': (String id) {},
        'ticker': ValueNotifier<int>(0),
      }));
      await pumpWalk(tester, visitorOf(otherFull, mine: false), other: otherFull);
      if (sameDay) {
        final clock = DateFormat('h:mm a', AppLanguage.code).format(local);
        expect(find.text(ProfileStrings.lastSeenWithValue.tr(namedArgs: {'time': clock})), findsOneWidget);
      } else {
        expect(find.textContaining('Last seen'), findsOneWidget);
      }
    });
  });

  test('the row button of a list says Follow, a verb, never the name of a list', () {
    expect(ProfileStrings.follow, 'Follow');
    expect(SocialStrings.followed, 'Followed');
  });
}
