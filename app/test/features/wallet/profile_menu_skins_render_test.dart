// The classic profile card draws what features register in profileMenuEntries:
// an entry shows, one hidden for that skin (or by its own `visible`) does not,
// and rows come out in `order`. The other skins (header art, asri, zujaji)
// belong to the themes feature and are tested there.

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/wallet/presentation/bloc/my_store/my_store_bloc.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/layout/presentation/menu/menu_grid_card.dart';

class _UserBloc extends Bloc<BaseGetMyDataEvent, FetchUserDataState>
    implements FetchUserDataBloc {
  _UserBloc() : super(const FetchUserDataState());
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _StoreBloc extends Bloc<BaseMyStoreEvent, MyStoreState>
    implements MyStoreBloc {
  _StoreBloc() : super(const MyStoreState());
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Widget _icon(BuildContext c) => const SizedBox();

ProfileMenuEntry _entry(String id, int order,
        {Map<ProfileMenuSkin, ProfileMenuSpot> spots = const {},
        bool Function(BuildContext)? visible}) =>
    ProfileMenuEntry(
      id: id,
      order: order,
      titleKey: 'T_$id',
      iconBuilder: _icon,
      onTap: (_) {},
      spots: spots,
      visible: visible,
    );

Map<ProfileMenuSkin, ProfileMenuSpot> _hiddenIn(ProfileMenuSkin skin) =>
    {skin: ProfileMenuSpot.hidden};

void main() {
  final di = GetIt.instance;

  setUp(() {
    profileMenuEntries.clear();
    di.registerSingleton<FetchUserDataBloc>(_UserBloc());
    di.registerSingleton<MyStoreBloc>(_StoreBloc());
  });
  tearDown(() async {
    profileMenuEntries.clear();
    await di.reset();
  });

  Future<void> pump(WidgetTester t, Widget w) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(360, 800),
      builder: (_, __) => MaterialApp(
        navigatorKey: navKey,
        home: Scaffold(body: SingleChildScrollView(child: w)),
      ),
    ));
    await t.pump();
  }

  void register(ProfileMenuSkin skin) {
    profileMenuEntries
      ..register(_entry('b_second', 20))
      ..register(_entry('a_first', 10))
      ..register(_entry('gone_in_skin', 15, spots: _hiddenIn(skin)))
      ..register(_entry('gone_by_visible', 16, visible: (_) => false));
  }

  void expectDrawn(WidgetTester t, {bool across = false}) {
    expect(find.text('T_a_first'), findsOneWidget);
    expect(find.text('T_b_second'), findsOneWidget);
    expect(find.text('T_gone_in_skin'), findsNothing);
    expect(find.text('T_gone_by_visible'), findsNothing);
    final first = t.getTopLeft(find.text('T_a_first'));
    final second = t.getTopLeft(find.text('T_b_second'));
    expect(across ? first.dx : first.dy, lessThan(across ? second.dx : second.dy),
        reason: 'order 10 draws above order 20');
  }

  testWidgets('classic card', (t) async {
    register(ProfileMenuSkin('classic'));
    await pump(t, const MenuGridCard());
    expectDrawn(t, across: true);
  });

        test('headerArt spot filter: hidden and order (data level)', () {
    register(ProfileMenuSkin('header_art'));
    final ids = profileMenuEntriesAt(
            ProfileMenuSkin('header_art'), ProfileMenuSpot.standard)
        .map((e) => e.id)
        .toList();
    expect(ids, ['a_first', 'gone_by_visible', 'b_second']);
  });
}
