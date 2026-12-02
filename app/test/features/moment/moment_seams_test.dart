import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/features/moment/data/moment_feed_source.dart';
import 'package:general/src/features/moment/moment_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/moment/moment.dart';
import 'package:general/src/features/moment/domain/usecases/fetch_moment_gift_use_case.dart';
import 'package:general/src/features/moment/domain/usecases/report_moment_uc.dart';
import 'package:general/src/features/moment/presentation/bloc/moment_gift_bloc/moment_gift_bloc.dart';
import 'package:general/src/features/moment/presentation/moment_gift_sent.dart';
import 'package:general/src/features/moment/presentation/moment_nav_tab.dart';
import 'package:general/src/features/moment/moment_page_tab.dart';
import 'package:general/src/features/moment/moment_module.dart';
import 'package:general/src/features/moment/presentation/view/moment_page.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/moment/presentation/profile_moments_tab.dart';

class _Repo extends Fake implements BaseMomentRepository {}

class _GiftBloc extends MomentGiftBloc {
  _GiftBloc()
      : super(
            fetchMomentUseCase:
                FetchMomentGiftUseCase(baseMomentRepository: _Repo()));
  final events = <Object>[];
  @override
  void add(MomentGiftEvent event) => events.add(event);
}

/// The seams never ask the server: any call on it is a defect of the test.
class _NoDio implements DioFactory {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('the seams test made a request: ${invocation.memberName}');
}

class _FeedBloc extends MomentBloc {
  _FeedBloc(this.loaded)
      : super(
          feedSource: MomentFeedSource(_NoDio()),
          fetchMomentUseCase: FetchMomentUseCase(baseMomentRepository: _Repo()),
          addMomentUseCase: AddMomentUseCase(baseMomentRepository: _Repo()),
          deleteMomentUseCase:
              DeleteMomentUseCase(baseMomentRepository: _Repo()),
          likeMomentUseCase: LikeMomentUseCase(baseMomentRepository: _Repo()),
          reportMomentUC: ReportMomentUC(baseRepositoryMoment: _Repo()),
        );
  final bool loaded;
  final events = <Object>[];
  @override
  MomentStates get state =>
      super.state.copyWith(reqState: loaded ? RequestState.loaded : RequestState.loading);
  @override
  void add(MomentEvent event) => events.add(event);
}

void main() {
  testWidgets('a confirmed gift refreshes the gifts, closes the sheet, shows the message',
      (tester) async {
    final bloc = _GiftBloc();
    final toasts = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (sheet) => TextButton(
                onPressed: () => onMomentGiftSent(sheet,
                    momentId: 7,
                    message: 'sent!',
                    giftBloc: bloc,
                    toast: (_, m) => toasts.add(m)),
                child: const Text('sheet'),
              ),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('sheet'), findsOneWidget);

    await tester.tap(find.text('sheet'));
    await tester.pumpAndSettle();

    expect(find.text('sheet'), findsNothing);
    expect(bloc.events.single, isA<GetMomentGifts>());
    expect((bloc.events.single as GetMomentGifts).userId, 7);
    expect(toasts, ['sent!']);
  });

  test('entering the tab loads the feed only when it is not loaded yet', () {
    final fresh = _FeedBloc(false);
    enterMomentTab(fresh);
    expect(fresh.events.single, isA<FetchMomentData>());

    final loaded = _FeedBloc(true);
    enterMomentTab(loaded);
    expect(loaded.events, isEmpty);
  });

  test('the moments profile tab is a section the moment feature offers', () {
    expect(momentProfileSection.id, 'moment');
    expect(momentProfileSection.feature, 'moments');
    expect(momentProfileSection.placement, UserProfilePlacement.tab);
    expect(momentProfileSection.order, 10); // before reels
    expect(momentProfileSection.titleKey, MomentStrings.profileTabMoments);
  });

  testWidgets('opening the profile tab loads one user moments only', (tester) async {
    final feed = _FeedBloc(false);
    await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
            home: Scaffold(
                body: ProfileMomentsTab(userId: '42', momentBloc: feed)))));
    expect(feed.events.length, 2);
    expect(feed.events[0], isA<ResetMyMomentsEvent>());
    expect(feed.events[1], isA<FetchMyMomentData>());
    final fetch = feed.events.whereType<FetchMyMomentData>().single;
    expect(fetch.userId, '42');
  });

  test('extra tabs wake once when opened, never for the moments tab', () {
    var meet = 0;
    var other = 0;
    final tabs = [
      MomentPageTab(
          id: 'meet', order: 20, labelKey: 'a', pageBuilder: (_) => const SizedBox(), onEntered: () => meet++),
      MomentPageTab(
          id: 'x', order: 30, labelKey: 'b', pageBuilder: (_) => const SizedBox(), onEntered: () => other++),
    ];
    enterMomentPageTab(tabs, 0);
    expect([meet, other], [0, 0]);
    enterMomentPageTab(tabs, 1);
    expect([meet, other], [1, 0]);
    enterMomentPageTab(tabs, 2);
    expect([meet, other], [1, 1]);
    enterMomentPageTab(tabs, 3); // out of range: nothing
    expect([meet, other], [1, 1]);
  });

  test('the module registers the profile section', () {
    userProfileSections.clear();
    MomentModule().registerDependencies(GetIt.asNewInstance());
    final s = userProfileSections.all.singleWhere((e) => e.id == 'moment');
    expect(s.placement, UserProfilePlacement.tab);
    userProfileSections.clear();
  });
}
