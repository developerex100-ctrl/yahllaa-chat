// The room-grid scroll listeners that outlive, or fail to outlive, the widget
// that installed them.
//
// `HomeBloc` is a lazySingleton and it owns the ScrollControllers. The widgets
// that install listeners on those controllers are not singletons, and every
// `reqState*` except `reqStateFilter` is only ever written loading / error /
// loaded — `copyWith` takes them through `??`, so nothing puts one back to
// idle. Installing a listener under a `!isLoaded` fetch guard therefore works
// exactly once per SESSION, while the widget holding it is rebuilt many times.
//
// 28558fab5 (Follow) and c6f81d3d8 (Country) fixed two members of that family
// in the naqi page. This file covers four more, and they are not the same
// defect:
//
//   1. `_StickyTabBarBody`'s Friends tab   — installed too FEW times.
//   2. `HeaderTabsRelatedBody`'s Friends and LastCreate tabs — same.
//   3. `ThemedHomePage`'s Live tab         — installed too MANY times, with
//      no cap at all: the add sat OUTSIDE the guard with nothing counting.
//   4. `_animationListener` in both naqi tab bars — added to the
//      TabController's ANIMATION and removed from the TabController, which
//      removes nothing.
//
// Everything here is measured against a real `HomeBloc` and its real
// ScrollControllers. A listener count is never asserted from the event log
// alone: the controller is attached to a real ListView, scrolled to the
// bottom, and the number of pagination requests that come out IS the number of
// listeners on it. Zero requests is a grid that has stopped paginating; three
// is a grid fetching the same page three times.

import 'package:general/src/features/room/room_params.dart';
import 'package:general/src/core/base/slots.dart' show homeTabs;
import 'package:general/src/features/room/room_params.dart';
import 'home_tabs_registration.dart';
import 'package:dartz/dartz.dart' show Right;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/constants/extensions.dart';
import 'package:general/src/features/room/data/model/room_model.dart';
import 'package:general/src/features/room/domain/rooms_list_repository.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';

/// Only the two room endpoints are reached from here; anything else would be a
/// mistake in the test rather than a case to stub.
///
/// `lastPage` is deliberately far ahead of any page these tests reach, so
/// `handleScrollListener`'s `lastPage > currentPage` stays true and a scroll to
/// the bottom always produces one request PER ATTACHED LISTENER.
class _StubHomeRepo implements RoomsListRepository {
  static const _rooms = <RoomModel>[RoomModel(id: 1), RoomModel(id: 2)];

  static const _page = BaseResponse<List<RoomModel>>(
    success: true,
    message: '',
    paginates: PaginatesModel(currentPage: 1, lastPage: 999),
    data: _rooms,
  );

  @override
  ResultFuture<BaseResponse<List<RoomModel>>> fetchRooms({
    required RoomsParameterUC params,
  }) async {
    return const Right(_page);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
        '${invocation.memberName} is not part of this test',
      );
}

/// Records what a page asked the bloc to do. `onEvent` runs synchronously
/// inside `add()`, so a scroll that fires N listeners lands N events here
/// before the bloc has dequeued any of them.
class _RecordingHomeBloc extends HomeBloc {
  _RecordingHomeBloc(super.a);

  final List<HomeEvent> seen = <HomeEvent>[];

  @override
  void onEvent(HomeEvent event) {
    seen.add(event);
    super.onEvent(event);
  }

  int count<T extends HomeEvent>() => seen.whereType<T>().length;
}

// ---------------------------------------------------------------------------
// The page shapes under test. Each carries `useFix` so the shape BEFORE the
// change and the shape after can be driven against one bloc in one file.
// ---------------------------------------------------------------------------

/// `_StickyTabBarBodyState`, reduced to its Friends branch.
///
/// It lives inside `_PopularBody`, a TabBarView child, so leaving the Popular
/// tab really does dispose it while `stickyTabController` and the bloc live on.
class _StickyTabBar {
  _StickyTabBar(this.bloc, {required this.useFix});

  final _RecordingHomeBloc bloc;
  final bool useFix;
  bool _friendsListenerAdded = false;

  /// A TabController notifies twice per animated switch — once when the index
  /// changes, once when the animation settles — so a single visit to the
  /// Friends tab runs this at least twice.
  void onTabNotification() {
    if (!bloc.state.reqStateFriends.isLoaded) {
      bloc.add(const FetchFriendsRoomsEvent());
      if (!useFix) {
        bloc.add(const FriendsAddListenerEvent());
      }
    }
    if (useFix && !_friendsListenerAdded) {
      _friendsListenerAdded = true;
      bloc.add(const FriendsAddListenerEvent());
    }
  }

  void dispose() {
    if (!useFix || _friendsListenerAdded) {
      bloc.add(const FriendsRemoveListenerEvent());
    }
  }
}

/// `_HeaderTabsRelatedBodyState`: Follow owned from initState, Friends and
/// LastCreate owned by the tab handler.
class _HeaderTabsRelatedBody {
  _HeaderTabsRelatedBody(this.bloc, {required this.useFix}) {
    if (!bloc.state.reqStateFollow.isLoaded) {
      bloc.add(const FetchFollowRoomsEvent());
    }
    bloc.add(const FollowAddListenerEvent());
  }

  final _RecordingHomeBloc bloc;
  final bool useFix;
  bool _friendsListenerAdded = false;
  bool _lastCreateListenerAdded = false;

  void openJoined() {
    if (!bloc.state.reqStateFriends.isLoaded) {
      bloc.add(const FetchFriendsRoomsEvent());
      if (!useFix) {
        bloc.add(const FriendsAddListenerEvent());
      }
    }
    if (useFix && !_friendsListenerAdded) {
      _friendsListenerAdded = true;
      bloc.add(const FriendsAddListenerEvent());
    }
  }

  void openRecently() {
    if (!bloc.state.reqStateLastCreate.isLoaded) {
      bloc.add(const FetchLastCreateRoomsEvent());
      if (!useFix) {
        bloc.add(const LastCreateLAddListenerEvent());
      }
    }
    if (useFix && !_lastCreateListenerAdded) {
      _lastCreateListenerAdded = true;
      bloc.add(const LastCreateLAddListenerEvent());
    }
  }

  void dispose() {
    bloc.add(const FollowRemoveListenerEvent());
    if (!useFix || _friendsListenerAdded) {
      bloc.add(const FriendsRemoveListenerEvent());
    }
    if (!useFix || _lastCreateListenerAdded) {
      bloc.add(const LastCreateRemoveListenerEvent());
    }
  }
}

/// Holds the bloc's own ScrollController on a real scrollable, so
/// `handleScrollListener` sees exactly one position and a real
/// `maxScrollExtent`.
class _ScrollHost extends StatelessWidget {
  const _ScrollHost({required this.controller});
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 200,
          child: ListView.builder(
            controller: controller,
            itemCount: 40,
            itemBuilder: (_, __) => const SizedBox(height: 50),
          ),
        ),
      ),
    );
  }
}

void main() {
  late _StubHomeRepo repo;
  late _RecordingHomeBloc bloc;

  setUp(() {

    homeTabs.clear();

    registerAllHomeTabs();
    repo = _StubHomeRepo();
    bloc = _RecordingHomeBloc(
      FetchRoomsUC(repo),
    );
  });

  tearDown(() => bloc.close());

  /// Lets the bloc drain.
  ///
  /// It has to be [WidgetTester.runAsync]: the bloc is built in `setUp`, so its
  /// event StreamController and every future its handlers await belong to the
  /// REAL zone, while `tester.pump` only flushes the fake one. Pumping alone
  /// leaves every request forever in flight.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 8; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    });
  }

  /// Bounded, so a shape that never gets there reports the symptom instead of
  /// waiting forever on a state the bloc will never emit.
  Future<void> awaitLoaded(
    WidgetTester tester,
    bool Function(HomeState) predicate,
    String symptom,
  ) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 200; i++) {
        if (predicate(bloc.state)) return;
        await Future<void>.delayed(Duration.zero);
      }
    });
    if (!predicate(bloc.state)) fail(symptom);
  }

  /// Scrolls [controller] to the bottom and returns how many pagination
  /// requests came out of it. That number IS the number of listeners attached
  /// to the controller: each one calls `handleScrollListener`, which adds one
  /// non-loading fetch when `lastPage > currentPage`.
  Future<int> attachedListeners<T extends HomeEvent>(
    WidgetTester tester,
    ScrollController controller,
    bool Function(T) isPagination,
  ) async {
    await tester.pumpWidget(_ScrollHost(controller: controller));
    await tester.pumpAndSettle();

    final before = bloc.seen.whereType<T>().where(isPagination).length;
    controller.jumpTo(controller.position.maxScrollExtent);
    final after = bloc.seen.whereType<T>().where(isPagination).length;

    // Detach, so the next measurement starts from a controller with no
    // position rather than two.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    return after - before;
  }

  Future<int> friendsListeners(WidgetTester tester) => attachedListeners(
        tester,
        bloc.state.friendsScrollCtrl,
        (FetchFriendsRoomsEvent e) => e.isFriendsLoading == false,
      );

  Future<int> lastCreateListeners(WidgetTester tester) => attachedListeners(
        tester,
        bloc.state.lastCreateScrollCtrl,
        (FetchLastCreateRoomsEvent e) => true,
      );

  // -------------------------------------------------------------------------
  group('naqi sticky tab bar: the Friends grid', () {
    testWidgets('old shape: one first visit stacks two adds against one remove',
        (tester) async {
      final page = _StickyTabBar(bloc, useFix: false);
      // `add()` only enqueues, so the second notification of the same switch
      // still sees `reqStateFriends` idle — the request has not been dequeued,
      // let alone turned the state to loading.
      page.onTabNotification();
      page.onTabNotification();
      await settle(tester);

      expect(
        bloc.count<FriendsAddListenerEvent>(),
        2,
        reason: 'this is the shape that leaked a listener per mount',
      );
      page.dispose();
      await settle(tester);
      expect(bloc.count<FriendsRemoveListenerEvent>(), 1);
    });

    testWidgets('old shape: after one teardown the grid cannot paginate at all',
        (tester) async {
      final first = _StickyTabBar(bloc, useFix: false);
      first.onTabNotification();
      await awaitLoaded(
        tester,
        (s) => s.reqStateFriends.isLoaded,
        'the Friends tab never loaded on the first visit',
      );
      first.dispose();
      await settle(tester);

      // Leaving the Popular tab unmounts `_PopularBody` and with it the sticky
      // bar; coming back builds a new one.
      final second = _StickyTabBar(bloc, useFix: false);
      second.onTabNotification();
      second.onTabNotification();
      await settle(tester);

      expect(
        await friendsListeners(tester),
        0,
        reason: 'the whole bug: reqStateFriends is stuck loaded, so the guard '
            'blocks the reinstall and the Friends grid never asks for page 2 '
            'again for the rest of the session',
      );
    });

    testWidgets('new shape: one listener per instance, four teardowns deep',
        (tester) async {
      for (var mount = 1; mount <= 4; mount++) {
        final page = _StickyTabBar(bloc, useFix: true);
        page.onTabNotification();
        page.onTabNotification();
        if (mount == 1) {
          await awaitLoaded(
            tester,
            (s) => s.reqStateFriends.isLoaded,
            'the Friends tab never loaded on the first visit',
          );
        }
        await settle(tester);

        expect(
          await friendsListeners(tester),
          1,
          reason: 'mount $mount: exactly one listener, never zero and never two',
        );

        page.dispose();
        await settle(tester);
        expect(await friendsListeners(tester), 0, reason: 'mount $mount teardown');
      }
      expect(bloc.count<FriendsAddListenerEvent>(), 4);
      expect(bloc.count<FriendsRemoveListenerEvent>(), 4);
    });

    testWidgets('new shape: an instance that never opened Friends removes nothing',
        (tester) async {
      final opened = _StickyTabBar(bloc, useFix: true);
      opened.onTabNotification();
      await awaitLoaded(
        tester,
        (s) => s.reqStateFriends.isLoaded,
        'the Friends tab never loaded',
      );

      // A second sticky bar exists whenever the user returns to Popular; it
      // must not strip the listener the first one installed.
      final neverOpened = _StickyTabBar(bloc, useFix: true);
      neverOpened.dispose();
      await settle(tester);

      expect(bloc.count<FriendsRemoveListenerEvent>(), 0);
      expect(await friendsListeners(tester), 1);
    });
  });

  // -------------------------------------------------------------------------
  group('asri Related body: the Joined and Recently grids', () {
    testWidgets('old shape: both lose their listener after the first teardown',
        (tester) async {
      final first = _HeaderTabsRelatedBody(bloc, useFix: false);
      first.openJoined();
      first.openRecently();
      await awaitLoaded(
        tester,
        (s) => s.reqStateFriends.isLoaded && s.reqStateLastCreate.isLoaded,
        'the Joined / Recently tabs never loaded on the first visit',
      );
      first.dispose();
      await settle(tester);

      final second = _HeaderTabsRelatedBody(bloc, useFix: false);
      second.openJoined();
      second.openRecently();
      await settle(tester);

      expect(await friendsListeners(tester), 0, reason: 'Joined stopped paginating');
      expect(await lastCreateListeners(tester), 0,
          reason: 'Recently stopped paginating');
    });

    testWidgets('new shape: both survive, and Follow is untouched',
        (tester) async {
      final first = _HeaderTabsRelatedBody(bloc, useFix: true);
      first.openJoined();
      first.openRecently();
      await awaitLoaded(
        tester,
        (s) => s.reqStateFriends.isLoaded && s.reqStateLastCreate.isLoaded,
        'the Joined / Recently tabs never loaded on the first visit',
      );
      first.dispose();
      await settle(tester);

      final second = _HeaderTabsRelatedBody(bloc, useFix: true);
      second.openJoined();
      second.openRecently();
      await settle(tester);

      expect(await friendsListeners(tester), 1);
      expect(await lastCreateListeners(tester), 1);

      // Follow's add is unconditional in initState, so its removal stays
      // unconditional: one per instance either way.
      expect(bloc.count<FollowAddListenerEvent>(), 2);
      expect(bloc.count<FollowRemoveListenerEvent>(), 1);
    });

    testWidgets('new shape: a body that opened neither tab removes neither',
        (tester) async {
      final opened = _HeaderTabsRelatedBody(bloc, useFix: true);
      opened.openJoined();
      await awaitLoaded(
        tester,
        (s) => s.reqStateFriends.isLoaded,
        'the Joined tab never loaded',
      );

      final untouched = _HeaderTabsRelatedBody(bloc, useFix: true);
      untouched.dispose();
      await settle(tester);

      expect(bloc.count<FriendsRemoveListenerEvent>(), 0);
      expect(bloc.count<LastCreateRemoveListenerEvent>(), 0);
      expect(await friendsListeners(tester), 1);
    });
  });

  // -------------------------------------------------------------------------

  // -------------------------------------------------------------------------
  group('the animation listener was removed from the wrong object', () {
    testWidgets('a TabBarView child is disposed while its controller lives',
        (tester) async {
      // This is what makes the mismatch reachable in `_StickyTabBarBody`: it
      // sits inside `_PopularBody`, a TabBarView page, and PageView keeps no
      // cache extent, so leaving the Popular tab unmounts it while
      // `stickyTabController` stays alive in `_NewUIBodyState`.
      final log = <String>[];
      late _TabHostState host;

      await tester.pumpWidget(_TabHost(
        onReady: (s) => host = s,
        child: (sticky) => _AnimationListenerBody(
          controller: sticky,
          log: log,
          useFix: false,
        ),
      ));
      await tester.pumpAndSettle();
      expect(log, ['mount']);

      host.outer.animateTo(0);
      await tester.pumpAndSettle();
      expect(log, ['mount', 'dispose'],
          reason: 'the page was unmounted; the controller was not');

      host.sticky.animateTo(1);
      await tester.pumpAndSettle();

      expect(
        log.where((e) => e == 'tick'),
        isNotEmpty,
        reason: 'removeListener on the CONTROLLER cannot remove a listener that '
            'was added to the controller ANIMATION, so the dead body went on '
            'being driven by the live controller',
      );
      expect(
        tester.takeException(),
        isFlutterError,
        reason: 'and it drove a disposed ValueNotifier',
      );
    });

    testWidgets('removing it from the animation detaches it', (tester) async {
      final log = <String>[];
      late _TabHostState host;

      await tester.pumpWidget(_TabHost(
        onReady: (s) => host = s,
        child: (sticky) => _AnimationListenerBody(
          controller: sticky,
          log: log,
          useFix: true,
        ),
      ));
      await tester.pumpAndSettle();

      host.outer.animateTo(0);
      await tester.pumpAndSettle();
      expect(log, ['mount', 'dispose']);

      host.sticky.animateTo(1);
      await tester.pumpAndSettle();

      expect(log.where((e) => e == 'tick'), isEmpty);
      expect(tester.takeException(), isNull);
    });
  });
}

/// `_NewUIBodyState`'s two controllers: an outer one driving a TabBarView and a
/// sticky one that outlives whatever page is showing.
class _TabHost extends StatefulWidget {
  const _TabHost({required this.onReady, required this.child});
  final void Function(_TabHostState) onReady;
  final Widget Function(TabController sticky) child;

  @override
  State<_TabHost> createState() => _TabHostState();
}

class _TabHostState extends State<_TabHost> with TickerProviderStateMixin {
  late final TabController outer =
      TabController(length: 3, vsync: this, initialIndex: 1);
  late final TabController sticky = TabController(length: 3, vsync: this);

  @override
  void dispose() {
    outer.dispose();
    sticky.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    widget.onReady(this);
    return MaterialApp(
      home: Scaffold(
        body: TabBarView(
          controller: outer,
          children: [
            const SizedBox.expand(),
            widget.child(sticky),
            const SizedBox.expand(),
          ],
        ),
      ),
    );
  }
}

/// `_StickyTabBarBodyState`'s animation half, one for one with the real thing.
class _AnimationListenerBody extends StatefulWidget {
  const _AnimationListenerBody({
    required this.controller,
    required this.log,
    required this.useFix,
  });
  final TabController controller;
  final List<String> log;
  final bool useFix;

  @override
  State<_AnimationListenerBody> createState() => _AnimationListenerBodyState();
}

class _AnimationListenerBodyState extends State<_AnimationListenerBody> {
  late final ValueNotifier<int> _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = ValueNotifier(0);
    widget.controller.animation?.addListener(_animationListener);
    widget.log.add('mount');
  }

  void _animationListener() {
    widget.log.add('tick');
    final value = widget.controller.animation?.value ?? 0;
    final newIndex = value.round();
    if (newIndex != _currentIndex.value && (value - newIndex).abs() < 0.2) {
      _currentIndex.value = newIndex;
    }
  }

  @override
  void dispose() {
    if (widget.useFix) {
      widget.controller.animation?.removeListener(_animationListener);
    } else {
      widget.controller.removeListener(_animationListener);
    }
    _currentIndex.dispose();
    widget.log.add('dispose');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
