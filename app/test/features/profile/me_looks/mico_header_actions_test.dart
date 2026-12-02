// The mico "me" page header and big buttons (owner, 2026-11-24: tego's profile is not like Mico's).
import 'package:flutter/material.dart';
import 'package:general/src/core/index.dart' show AppRole, ColorManager;
import 'package:general/src/features/profile/me_looks/mico/mico_actions.dart';
import 'package:general/src/features/profile/me_looks/mico/mico_ramps.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/id_look/decorated_id_view.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/routes/routes.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart' show MyDataModel, RequestState;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/me_looks/me_page.dart';
import 'package:general/src/core/base/loop_clock.dart';
import 'package:general/src/features/profile/me_looks/mico/mico_spec.dart';
import 'package:get_it/get_it.dart';

class _A implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _B implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Bloc extends FetchUserDataBloc {
  _Bloc() : super(_A(), _B()) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(
      reqState: RequestState.loaded,
      userEntity: MyDataModel.fromJson(const {'id': 3, 'name': 'Sara Ahmed', 'uid': '1234567', 'followers': 120, 'following': 45, 'friends': 12, 'visitors': 9}),
    ));
  }
}

final List<String> _opened = [];

Future<void> _pump(WidgetTester tester, MePageSpec spec) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(390, 844),
    builder: (_, __) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(padding: const EdgeInsets.only(top: 44), viewPadding: const EdgeInsets.only(top: 44)),
        child: child!,
      ),
      home: MePage(spec: spec),
      onGenerateRoute: (settings) {
        _opened.add(settings.name ?? '');
        return MaterialPageRoute(settings: settings, builder: (_) => const SizedBox());
      },
    ),
  ));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
  });

  tearDown(() async {
    LoopClock.freeze(null);
    Places.clear();
    profileMenuEntries.clear();
    _opened.clear();
    await GetIt.instance.reset();
  });

  testWidgets('the settings gear sits at the far side of the top bar after the edit button and opens the settings screen', (tester) async {
    await _pump(tester, micoMeSpec);
    final gear = find.byKey(const Key('mico.header.settings'));
    expect(gear, findsOneWidget);
    final edit = tester.getRect(find.byIcon(Icons.edit_outlined));
    expect(tester.getRect(gear).left, greaterThanOrEqualTo(edit.right - 1), reason: 'the gear is the last of the two, at the end of the bar');
    expect(tester.getRect(gear).right, lessThanOrEqualTo(390));
    await tester.tap(gear);
    await tester.pumpAndSettle();
    expect(find.byType(Navigator), findsWidgets);
    expect(_opened, contains(Routes.settingsScreen));
  });

  testWidgets('the ID line is plain text with its own copy mark once, no filled pill behind it', (tester) async {
    await _pump(tester, micoMeSpec);
    expect(find.byType(DecoratedIdView), findsOneWidget);
    final pill = find.ancestor(of: find.byType(DecoratedIdView), matching: find.byType(Container)).first;
    expect(tester.widget<Container>(pill).decoration, isNull, reason: 'the translucent pill is gone');
    expect(find.byIcon(Icons.copy_outlined), findsNothing, reason: 'no second copy icon beside the one the ID line draws');
  });

  ProfileMenuEntry row(String id, {int order = 1, bool Function(BuildContext)? visible, void Function(BuildContext)? onTap}) =>
      ProfileMenuEntry(id: id, order: order, feature: 'fake', titleKey: 'Row $id', iconBuilder: (_) => const Icon(Icons.circle), onTap: onTap ?? (_) {}, visible: visible);

  testWidgets('the avatar has the ring and no camera badge: the photo is changed from the edit page', (tester) async {
    await _pump(tester, micoMeSpec);
    expect(find.byKey(const Key('mico.header.avatar_ring')), findsOneWidget);
    expect(find.byIcon(Icons.photo_camera_outlined), findsNothing);
  });

  testWidgets('the first big button is the broadcaster centre: it runs the agency row, and is not drawn while that row is hidden', (tester) async {
    var opened = 0;
    profileMenuEntries.register(row('wallet', order: 1));
    profileMenuEntries.register(row('agency', order: 2, onTap: (_) => opened++));
    await _pump(tester, micoMeSpec);
    expect(find.text('Broadcaster Center'), findsOneWidget);
    expect(find.text('Recharge coins'), findsOneWidget);
    await tester.tap(find.text('Broadcaster Center'));
    expect(opened, 1);
    expect(find.text('Row agency'), findsNothing, reason: 'the agency row is the big button, not a tile too');
  });

  testWidgets('with the agency row hidden the broadcaster button is not drawn and the coins button stays', (tester) async {
    profileMenuEntries.register(row('wallet', order: 1));
    profileMenuEntries.register(row('agency', order: 2, visible: (_) => false));
    await _pump(tester, micoMeSpec);
    expect(find.text('Broadcaster Center'), findsNothing);
    expect(find.text('Recharge coins'), findsOneWidget);
  });

  testWidgets('the coins button shows no diamonds: the diamonds stay in the wallet', (tester) async {
    profileMenuEntries.register(row('wallet'));
    await _pump(tester, micoMeSpec);
    expect(find.text('Diamonds'), findsNothing);
  });

  testWidgets('the tiles follow the real order: the bag, family, the store; the bag tile is there and there is no visitors tile (the counter above opens that list)', (tester) async {
    Places.register('social.relations', PlaceEntry(id: 'relations', feature: 'profile', data: {'open': (Map<String, Object?> a) async => null}));
    for (final id in const ['mall', 'family', 'bag', 'levels']) {
      profileMenuEntries.register(row(id, order: id.length));
    }
    await _pump(tester, micoMeSpec);
    Finder tile(String t) => find.descendant(of: find.byType(GridView), matching: find.text(t));
    double x(String t) => tester.getCenter(tile(t)).dx;
    double y(String t) => tester.getCenter(tile(t)).dy;
    expect(find.descendant(of: find.byType(GridView), matching: find.text('Visitors')), findsNothing, reason: 'the visitors counter is in the header; a tile for it repeats it');
    final order = ['Row levels', 'Row bag', 'Row family', 'Row mall'];
    // read row by row, left to right in the language's start-to-end direction (the test is LTR)
    final sorted = [...order]..sort((a, b) => y(a) == y(b) ? x(a).compareTo(x(b)) : y(a).compareTo(y(b)));
    expect(sorted, order);
  });

  testWidgets('the mico page paints its whole page: the panel header band is not laid behind it, the page is the surface colour', (tester) async {
    expect(micoMeSpec.paintsOwnPage, isTrue, reason: 'without it the panel band shows under the wash as a grey step and a strip of the panel colour');
    await _pump(tester, micoMeSpec);
    expect(tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor, AppRole.surface);
  });

  testWidgets('the name is bold and in the strongest ink of the page (black on the light page), not the body text grey', (tester) async {
    await _pump(tester, micoMeSpec);
    final style = tester.widget<Text>(find.text('Sara Ahmed')).style!;
    expect(style.fontWeight, FontWeight.w800);
    expect(style.color, ColorManager.inkOn(AppRole.surface));
    expect(ColorManager.contrastRatio(style.color!, AppRole.surface), greaterThan(15), reason: 'near black on the page, 16:1 on the real one');
  });

  testWidgets('the cards, the banner and the tiles have 8 dp corners and the page margin is 8 dp (the real one), not 15 and 16', (tester) async {
    profileMenuEntries.register(row('wallet', order: 1));
    profileMenuEntries.register(row('vip', order: 2));
    profileMenuEntries.register(row('mall', order: 3));
    await _pump(tester, micoMeSpec);
    final radii = <double>{};
    for (final e in find.byType(InkWell).evaluate()) {
      final r = (e.widget as InkWell).borderRadius;
      if (r != null) radii.add((r as BorderRadius).topLeft.x);
    }
    expect(radii, isNotEmpty);
    for (final r in radii) {
      expect(r, lessThanOrEqualTo(8.01), reason: 'no corner rounder than 8 dp on the cards, the banner and the tiles');
    }
    final tileInk = tester.widget<InkWell>(find.ancestor(of: find.text('Row mall'), matching: find.byType(InkWell)).first);
    expect((tileInk.borderRadius! as BorderRadius).topLeft.x, closeTo(5, 0.01), reason: 'a tile is 5 dp (14 px) on the real phone, the cards and the banner 8');
    final banner = tester.getRect(find.text('Row vip').first);
    expect(banner.left, greaterThan(8), reason: 'sanity: the text sits inside the banner');
    final tile = tester.getRect(find.ancestor(of: find.text('Row mall'), matching: find.byType(InkWell)).first);
    expect(tile.left, closeTo(8, 0.6), reason: 'the first tile starts at the 8 dp margin');
  });

  test('a tile is a hair off the page, not a grey step: near #FAFBFD on the white light page', () {
    final tile = MicoRamps.tile;
    expect(ColorManager.contrastRatio(tile, AppRole.surface), lessThan(1.06), reason: 'a tile that reads as a card but not as grey (it was 1.19)');
    expect(tile, isNot(AppRole.surface));
  });

  testWidgets('the coins button comes first and the broadcaster centre after it, tight together and parted by a slanted gap', (tester) async {
    profileMenuEntries.register(row('wallet', order: 1));
    profileMenuEntries.register(row('agency', order: 2));
    await _pump(tester, micoMeSpec);
    final coins = tester.getRect(find.text('Recharge coins'));
    final broadcaster = tester.getRect(find.text('Broadcaster Center'));
    expect(coins.center.dx, lessThan(broadcaster.center.dx), reason: 'the first at the start of the row (left in a left-to-right page)');
    final clips = find.descendant(of: find.byType(MicoBigButtons), matching: find.byType(ClipPath));
    expect(clips, findsNWidgets(2));
    final boxes = [for (var i = 0; i < 2; i++) tester.getRect(clips.at(i))];
    expect(boxes[0].right, greaterThan(boxes[1].left), reason: 'the two boxes overlap: the slant is cut inside them, not a gap between them');
    final first = tester.widget<ClipPath>(clips.at(0)).clipper!.getClip(boxes[0].size);
    expect(first.contains(Offset(boxes[0].width - 1, 1)), isFalse, reason: 'the top corner on the slanted side is cut: the edge leans, it is not straight');
    expect(first.contains(Offset(boxes[0].width * 0.4, boxes[0].height / 2)), isTrue);
  });

  testWidgets('the counters are bold italic numbers, and the avatar is about 84 across (the real one is smaller than the old 96)', (tester) async {
    Places.register('social.relations', PlaceEntry(id: 'relations', feature: 'profile', data: {'open': (Map<String, Object?> a) async => null}));
    await _pump(tester, micoMeSpec);
    final count = tester.widget<Text>(find.text('0').first);
    expect(count.style!.fontStyle, FontStyle.italic);
    expect(count.style!.fontWeight, FontWeight.w800);
    expect(tester.getSize(find.byKey(const Key('mico.header.avatar_ring'))).width, inInclusiveRange(80, 86), reason: 'it was 95.7 across');
  });

  testWidgets('the banner is 5 to 1 like its picture, and the tiles are 1.155 wide to high with 5 dp between them', (tester) async {
    profileMenuEntries.register(row('vip', order: 1));
    for (final id in const ['levels', 'bag', 'family', 'mall']) {
      profileMenuEntries.register(row(id, order: 5));
    }
    await _pump(tester, micoMeSpec);
    final banner = tester.getRect(find.ancestor(of: find.text('Row vip'), matching: find.byType(InkWell)).first);
    expect(banner.width / banner.height, closeTo(5, 0.05));
    final a = tester.getRect(find.ancestor(of: find.text('Row levels'), matching: find.byType(InkWell)).first);
    final b = tester.getRect(find.ancestor(of: find.text('Row bag'), matching: find.byType(InkWell)).first);
    expect(a.width / a.height, closeTo(1.155, 0.02));
    expect((b.left - a.right).abs(), closeTo(5, 0.6), reason: 'tiles are tight: about 14 px on the real phone');
  });
}
