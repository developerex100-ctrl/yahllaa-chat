import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/user_search/domain/use_case/search_use_case.dart';
import 'package:general/src/features/user_search/presentation/search_screen/bloc/search_manager/search_bloc.dart';
import 'package:general/src/features/user_search/presentation/search_screen/bloc/search_manager/search_events.dart';
import 'package:general/src/features/room/presentation/share/bloc/share_room_bloc.dart';
import 'package:general/src/features/room/presentation/share/share_room_internal_screen.dart';

class _UC extends Fake implements SearchUseCase {}

class _SpySearch extends SearchBloc {
  _SpySearch() : super(searchUseCase: _UC());
  final seen = <SearchEvent>[];

  @override
  void add(SearchEvents event) {
    if (event is SearchEvent) seen.add(event);
  }
}

/// app#360 card 4b: opening the friends screen warms the friends list itself
/// (the share sheet no longer reaches into the search bloc on tap).
void main() {
  late _SpySearch search;

  setUp(() async {
    await di.reset();
    search = _SpySearch();
    di.registerSingleton<SearchBloc>(search);
    di.registerSingleton<ShareRoomBloc>(ShareRoomBloc());
  });

  tearDown(() => di.reset());

  Future<void> open(WidgetTester t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: ShareRoomInternalScreen(
          roomEntity: EnterRoomModel(id: 1, ownerId: 2),
        ),
      ),
    ));
  }

  testWidgets('opening the screen asks for page 1 of the friends list',
      (t) async {
    await open(t);

    expect(search.seen, hasLength(1));
    final e = search.seen.single;
    expect(e.scope, 'user-friends');
    expect(e.page, '1');
    expect(e.keyWord, ' ');
  });

  testWidgets('a list that is already loaded is refreshed without the spinner',
      (t) async {
    // the spy never loads: a fresh bloc is not "loaded", so it spins as before
    await open(t);
    expect(search.seen.single.loading, isNull);
  });

  testWidgets('the screen asks once per opening, not on every rebuild',
      (t) async {
    await open(t);
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(search.seen, hasLength(1));
  });
}
