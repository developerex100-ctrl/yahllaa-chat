// The naqi home's Country tab going permanently blank after a page rebuild.
//
// `HomeBloc` is a lazySingleton; `_NewUIBody` is not — every
// pushNamedAndRemoveUntil(Routes.layout) tears the page down and builds a new
// one (the splash banner countdown and its skip button, a family exit, the
// agency add-all dialog, every post-login flow, and the shell's own
// re-navigation when the panel changes the UI variant).
//
// FilterRemoveListenerEvent, fired from that dispose, emptied `filteredRooms`,
// `filterCurrentPage` and `filterLastPage` but left `reqStateFilter` on
// `loaded`. The Country tab's guard is `!reqStateFilter.isLoaded`, so on the
// next page instance it refused to fetch — over a room list that had just been
// emptied. `HandlingDataWidget` renders `loaded` with zero rooms as its plain
// `child` (a `SizedBox.shrink()`, no retry button), so the tab was blank with
// no way back for the rest of the session.
//
// This is the shape 28558fab5 fixed for Follow, with a different cause: Follow
// keeps its rooms across the teardown and only loses the ScrollController
// listener, so a per-instance flag was the whole fix there. Here the state
// itself is destroyed, so the cure is in the bloc — the request state goes back
// to idle with the rest of the slice it describes. The page-side flag covers
// the second, independent defect: the listener add could stack.

import 'package:general/src/features/room/room_params.dart';
import 'package:dartz/dartz.dart';
import 'package:general/src/features/room/room_params.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/core/constants/extensions.dart';
import 'package:general/src/features/room/data/model/room_model.dart';
import 'package:general/src/features/room/domain/rooms_list_repository.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';

/// Only `fetchRooms` is reached by the Country slice; anything else would be a
/// mistake in the test rather than a case to stub.
class _StubHomeRepo implements RoomsListRepository {
  _StubHomeRepo();

  static const _rooms = <RoomModel>[RoomModel(id: 1), RoomModel(id: 2)];
  int fetchCalls = 0;

  @override
  ResultFuture<BaseResponse<List<RoomModel>>> fetchRooms({
    required RoomsParameterUC params,
  }) async {
    fetchCalls++;
    return const Right(
      BaseResponse<List<RoomModel>>(
        success: true,
        message: '',
        paginates: PaginatesModel(currentPage: 1, lastPage: 3),
        data: _rooms,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
        '${invocation.memberName} is not part of this test',
      );
}

/// Records what the page asked the bloc to do. This is the only way to see a
/// stacked listener add from outside — `ScrollController` does not expose a
/// listener count.
class _RecordingHomeBloc extends HomeBloc {
  _RecordingHomeBloc(super.fetchRooms);

  final List<HomeEvent> seen = <HomeEvent>[];

  @override
  void onEvent(HomeEvent event) {
    seen.add(event);
    super.onEvent(event);
  }
}

/// One instance of `_NewUIBodyState`, reduced to the Country branch of
/// `_addListener` and the matching half of `dispose`.
///
/// [useInstanceFlag] false reproduces the page exactly as it was before this
/// change, so both shapes can be run against the same bloc in the same file.
class _CountryTabPageInstance {
  _CountryTabPageInstance(this.bloc, {required this.useInstanceFlag});

  final _RecordingHomeBloc bloc;
  final bool useInstanceFlag;
  bool _filterListenerAdded = false;

  /// The TabController notifies more than once per switch — once when the index
  /// changes and again when the animation settles — so this runs at least twice
  /// per visit to the Country tab.
  void onTabNotification({int countryId = 101}) {
    if (!bloc.state.reqStateFilter.isLoaded) {
      bloc.add(FilterPopularRoomsEvent(countryId: countryId));
      if (!useInstanceFlag) {
        bloc.add(const FilterAddListenerEvent());
      }
    }
    if (useInstanceFlag && !_filterListenerAdded) {
      _filterListenerAdded = true;
      bloc.add(const FilterAddListenerEvent());
    }
  }

  void dispose() {
    if (!useInstanceFlag || _filterListenerAdded) {
      bloc.add(const FilterRemoveListenerEvent());
    }
  }
}

void main() {
  late _StubHomeRepo repo;
  late _RecordingHomeBloc bloc;

  setUp(() {
    repo = _StubHomeRepo();
    bloc = _RecordingHomeBloc(FetchRoomsUC(repo));
  });

  tearDown(() => bloc.close());

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  /// Bounded, so the broken shape reports the symptom instead of hanging: with
  /// the guard blocking the fetch no state is ever emitted at all.
  Future<void> awaitFilterLoaded() => bloc.stream
      .firstWhere((s) => s.reqStateFilter.isLoaded)
      .timeout(
        const Duration(seconds: 2),
        onTimeout: () => fail(
          'the Country tab never loaded: the fetch guard blocked the request '
          'and the grid stayed empty',
        ),
      );

  group('Country tab survives a home page rebuild', () {
    test(
        'the teardown empties the filter slice, so it must not still report loaded',
        () async {
      bloc.add(const FilterPopularRoomsEvent(countryId: 101));
      await awaitFilterLoaded();
      expect(bloc.state.filteredRooms, hasLength(2));

      bloc.add(const FilterRemoveListenerEvent());
      await settle();

      // Before the fix this stayed `loaded` over an empty list: the flag every
      // consumer reads to decide "the rooms are already here" said yes while
      // the rooms were gone.
      expect(bloc.state.filteredRooms, isEmpty);
      expect(bloc.state.reqStateFilter, RequestState.idle);
      expect(bloc.state.reqStateFilter.isLoaded, isFalse);
      expect(bloc.state.filterCurrentPage, 1);
      expect(bloc.state.filterLastPage, -1);
    });

    test('a second page instance shows rooms again', () async {
      final first = _CountryTabPageInstance(bloc, useInstanceFlag: true);
      first.onTabNotification();
      await awaitFilterLoaded();
      expect(bloc.state.filteredRooms, hasLength(2));
      expect(repo.fetchCalls, 1);

      // Splash skip button / family exit / agency add-all / any post-login
      // flow: the page is thrown away and rebuilt, the bloc is not.
      first.dispose();
      await settle();
      expect(bloc.state.filteredRooms, isEmpty);

      final second = _CountryTabPageInstance(bloc, useInstanceFlag: true);
      second.onTabNotification();
      await awaitFilterLoaded();

      // The whole bug: before the fix the guard was false here, no fetch went
      // out, and the grid stayed at zero rooms for the rest of the session.
      expect(repo.fetchCalls, 2);
      expect(bloc.state.filteredRooms, hasLength(2));
      expect(bloc.state.reqStateFilter.isLoaded, isTrue);
    });

    test('and a third, and a fourth', () async {
      for (var mount = 1; mount <= 4; mount++) {
        final page = _CountryTabPageInstance(bloc, useInstanceFlag: true);
        page.onTabNotification();
        await awaitFilterLoaded();
        expect(bloc.state.filteredRooms, hasLength(2), reason: 'mount $mount');
        page.dispose();
        await settle();
      }
      expect(repo.fetchCalls, 4);
    });
  });

  group('the listener add is not stacked', () {
    // `add()` only enqueues, so on a first mount the fetch guard is still
    // `!isLoaded` when the second tab notification arrives — the request has
    // not been dequeued yet, let alone turned the state to `loading`.
    test('old shape: two notifications on one mount add the listener twice',
        () async {
      final page = _CountryTabPageInstance(bloc, useInstanceFlag: false);
      page.onTabNotification();
      page.onTabNotification();
      await settle();

      expect(
        bloc.seen.whereType<FilterAddListenerEvent>(),
        hasLength(2),
        reason: 'this is the shape that leaked a listener per mount',
      );
      page.dispose();
      await settle();
      // One remove against two adds: a listener outlives the page that owns it
      // and keeps firing pagination fetches for the rest of the session.
      expect(bloc.seen.whereType<FilterRemoveListenerEvent>(), hasLength(1));
    });

    test('new shape: the same two notifications add it once', () async {
      final page = _CountryTabPageInstance(bloc, useInstanceFlag: true);
      page.onTabNotification();
      page.onTabNotification();
      await settle();

      expect(bloc.seen.whereType<FilterAddListenerEvent>(), hasLength(1));
      page.dispose();
      await settle();
      expect(bloc.seen.whereType<FilterRemoveListenerEvent>(), hasLength(1));
    });

    test('a page instance that never opened the Country tab removes nothing',
        () async {
      final page = _CountryTabPageInstance(bloc, useInstanceFlag: true);
      page.dispose();
      await settle();

      // The removal carries the slice reset, so firing it unpaired would wipe a
      // slice this instance never filled — and drop a listener it never
      // installed, which while a FilterRoomPage is open is that page's own.
      expect(bloc.seen.whereType<FilterRemoveListenerEvent>(), isEmpty);
    });
  });
}
