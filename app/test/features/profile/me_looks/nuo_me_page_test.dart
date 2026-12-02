// The "me" page of the nuo look: the shape of Naddy Star's (theme header, check-in icon, identity row, three counters, wallet card, VIP + wealth cards, rows in white cards),
// built from the rows and places other features register; a thing nobody fills is not drawn.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart' show AppThemeMode, MyDataModel, RequestState, ThemeChoice;
import 'package:general/src/core/ui/theme_header.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/me_looks/me_page.dart';
import 'package:general/src/features/profile/me_looks/nuo/nuo_first_charge.dart';
import 'package:general/src/features/profile/me_looks/nuo/nuo_spec.dart';
import 'package:general/src/features/profile/profile_reads.dart';
import 'package:general/src/features/themes/palettes/nuo_palette.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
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
      userEntity: MyDataModel.fromJson(const {'id': 3, 'name': 'Sara Ahmed', 'uid': '1234567', 'followers': 120, 'following': 45}),
    ));
  }
}

const _ids = ['wallet', 'vip', 'levels', 'mall', 'bag', 'medals', 'daily_prize', 'daily_tasks', 'family'];

void _rows(List<String> opened, {List<String> ids = _ids}) {
  var order = 1;
  for (final id in ids) {
    profileMenuEntries.register(ProfileMenuEntry(
      id: id,
      order: order++,
      feature: 'fake',
      titleKey: 'Row $id',
      iconBuilder: (_) => const Icon(Icons.circle),
      onTap: (_) => opened.add(id),
    ));
  }
}

Future<void> _pump(WidgetTester tester, {TextDirection dir = TextDirection.ltr, double width = 390}) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(390, 844),
    builder: (_, __) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(padding: const EdgeInsets.only(top: 44), viewPadding: const EdgeInsets.only(top: 44)),
        child: Directionality(textDirection: dir, child: child!),
      ),
      home: MePage(spec: nuoMeSpec),
    ),
  ));
  await tester.pump();
  tester.takeException();
}

final List<String> _relationTabs = [];

void _relations() {
  _relationTabs.clear();
  Places.register('social.relations', PlaceEntry(id: 'rel', feature: 'fake', data: {'call': (Map<String, Object?> a) async {
    _relationTabs.add('${a['tab']}');
    return <String, Object?>{'ok': true};
  }}));
}

void main() {
  late List<String> opened;

  setUp(() {
    opened = [];
    GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc());
    registerThemePalettes();
    AppThemeMode.setForTest(ThemeChoice.light);
    Look.apply({themesPalettePoint: 'nuo'});
    _rows(opened);
  });

  tearDown(() async {
    AppThemeMode.setForTest(null);
    Look.reset();
    Places.clear();
    profileMenuEntries.clear();
    await GetIt.instance.reset();
  });

  testWidgets('the theme header is behind the top and melts into the nuo page colour', (tester) async {
    await _pump(tester);
    final header = tester.widget<ThemeHeader>(find.byType(ThemeHeader));
    expect(header.fadeTo, nuoPalette.light.page);
    expect(tester.getRect(find.byType(ThemeHeader)).top, 0);
  });

  testWidgets('the identity row: the picture first, then the name, and the UID under it', (tester) async {
    await _pump(tester);
    final avatar = tester.getRect(find.byType(ClipOval).first);
    final name = tester.getRect(find.byKey(const ValueKey('nuo_me_name')));
    final uid = tester.getRect(find.byKey(const ValueKey('nuo_me_uid')));
    expect(avatar.right, lessThanOrEqualTo(name.left), reason: 'the picture sits at the start, the name after it');
    expect(uid.top, greaterThan(name.bottom));
    expect(tester.widget<Text>(find.byKey(const ValueKey('nuo_me_uid'))).data, startsWith('UID:'));
  });

  // XD 11-30 ("NUO application user's profile page isn't appear"): the row opened the edit page, and nothing on the page opened the profile
  testWidgets('a tap on the identity row opens the own profile page through user.open, once, and never the edit page', (tester) async {
    final opens = <Map<String, Object?>>[];
    final edits = <Map<String, Object?>>[];
    Places.register('user.open', PlaceEntry(id: 'o', feature: 'fake', data: {'call': (Map<String, Object?> a) async { opens.add(a); return <String, Object?>{'ok': true}; }}));
    Places.register('user.edit', PlaceEntry(id: 'e', feature: 'fake', data: {'call': (Map<String, Object?> a) async { edits.add(a); return <String, Object?>{'ok': true}; }}));
    await _pump(tester);
    for (final part in ['nuo_me_identity', 'nuo_me_name']) {
      opens.clear();
      await tester.tap(find.byKey(ValueKey(part)));
      await tester.pump();
      expect(opens, hasLength(1), reason: 'a tap on $part opens the profile');
      expect(opens.single['userId'], isNull, reason: 'the own profile (no other user id)');
      expect(opens.single['context'], isA<BuildContext>());
    }
    expect(edits, isEmpty, reason: 'the edit page is the pencil of the profile page, not this row');
  });

  testWidgets('the daily check-in is the icon of the header, not a row, and a tap opens it', (tester) async {
    await _pump(tester);
    expect(find.byKey(const ValueKey('nuo_me_row_daily_prize')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('nuo_me_checkin')));
    expect(opened, ['daily_prize']);
  });

  testWidgets('no check-in icon when the daily prize registered no row', (tester) async {
    profileMenuEntries.clear();
    _rows(opened, ids: const ['wallet', 'mall']);
    await _pump(tester);
    expect(find.byKey(const ValueKey('nuo_me_checkin')), findsNothing);
  });

  testWidgets('four counters: following, fans, friends and visitors, each opens its list; charisma only once a feature fills it', (tester) async {
    _relations();
    await _pump(tester);
    expect(find.byKey(const ValueKey('nuo_me_following')), findsOneWidget);
    expect(find.byKey(const ValueKey('nuo_me_fans')), findsOneWidget);
    expect(find.byKey(const ValueKey('nuo_me_friends')), findsOneWidget);
    expect(find.byKey(const ValueKey('nuo_me_visitors')), findsOneWidget);
    expect(find.byKey(const ValueKey('nuo_me_charisma')), findsNothing, reason: 'nobody fills profile.charisma yet');
    for (final key in ['nuo_me_following', 'nuo_me_fans', 'nuo_me_friends', 'nuo_me_visitors']) {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pump();
    }
    expect(_relationTabs, ['following', 'followers', 'friends', 'visitors']);
    final number = tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('nuo_me_following')), matching: find.byType(Text)).first);
    expect(number.style!.fontSize, lessThanOrEqualTo(20.sp * 1.01), reason: 'the numbers are the size of the other themes, not 26');

    Places.register(profileCharismaPlace, PlaceEntry(id: 'c', feature: 'fake', data: {'read': (Object? extras) => 77}));
    await _pump(tester);
    expect(find.byKey(const ValueKey('nuo_me_charisma')), findsOneWidget);
    expect(find.text('77'), findsOneWidget);
  });

  testWidgets('the wallet card shows the coins and opens the wallet', (tester) async {
    await _pump(tester);
    expect(find.byKey(const ValueKey('nuo_me_wallet')), findsOneWidget);
    expect(find.byKey(const ValueKey('nuo_me_coins')), findsOneWidget);
    expect(find.text('Recharge first'), findsNothing, reason: 'no first-charge badge until the wallet says so');
  });

  testWidgets('without a VIP the card says "Not obtained" with the lion dimmed, and a tap on the card goes to the VIP page', (tester) async {
    await _pump(tester);
    expect(find.byKey(const ValueKey('nuo_me_vip_off')), findsOneWidget);
    expect(tester.widget<Opacity>(find.descendant(of: find.byKey(const ValueKey('nuo_me_vip_art')), matching: find.byType(Opacity)).first).opacity, lessThan(1));
    await tester.tap(find.byKey(const ValueKey('nuo_me_vip')));
    expect(opened, ['vip']);
  });

  testWidgets('the wealth and VIP cards centre their text and art on the body under the raised edge, not on the whole card', (tester) async {
    await _pump(tester);
    for (final (card, inner) in [('nuo_me_levels', 'nuo_me_level_zero'), ('nuo_me_levels', 'nuo_me_wealth_art'), ('nuo_me_vip', 'nuo_me_vip_off'), ('nuo_me_vip', 'nuo_me_vip_art')]) {
      final box = tester.getRect(find.byKey(ValueKey(card)));
      final mid = tester.getCenter(find.byKey(ValueKey(inner))).dy;
      expect(mid, greaterThan(box.top + box.height * 0.16 + (box.height * 0.84) * 0.45), reason: '$inner sits low enough to be inside the body of $card');
      expect(mid, lessThan(box.bottom), reason: '$inner is inside $card');
    }
  });

  testWidgets('the wealth card shows LV.0 and the place of the shield even at level zero', (tester) async {
    await _pump(tester);
    expect(find.byKey(const ValueKey('nuo_me_level_zero')), findsOneWidget);
    expect(find.text('LV.0'), findsOneWidget);
    expect(find.byKey(const ValueKey('nuo_me_wealth_art')), findsOneWidget);
  });

  testWidgets('with a VIP the dimmed badge is gone', (tester) async {
    MyDataModel.getInstance();
    Places.register(
      profileNameLookPlace,
      PlaceEntry(id: 'n', feature: 'fake', data: {'read': (Object? extras) => <String, Object?>{'emblem': 'https://x/vip3.png', 'grade': 3}}),
    );
    await _pump(tester);
    expect(find.byKey(const ValueKey('nuo_me_vip_off')), findsNothing);
    expect(tester.widgetList<Opacity>(find.descendant(of: find.byKey(const ValueKey('nuo_me_vip_art')), matching: find.byType(Opacity))), isEmpty, reason: 'the lion is not dimmed');
  });

  testWidgets('the rows follow Naddy Star: medals, our bag as the customisation centre, the store; then tasks; no row is invented; Settings is last', (tester) async {
    await _pump(tester);
    double y(String id) => tester.getRect(find.byKey(ValueKey('nuo_me_row_$id'))).top;
    expect(y('medals'), lessThan(y('bag')));
    expect(y('bag'), lessThan(y('mall')));
    expect(y('mall'), lessThan(y('family')), reason: 'the other registered rows are in the first card');
    expect(y('family'), lessThan(y('daily_tasks')), reason: 'the tasks are the second card');
    expect(y('daily_tasks'), lessThan(y('settings')));
    for (final own in ['wallet', 'vip', 'levels', 'daily_prize']) {
      expect(find.byKey(ValueKey('nuo_me_row_$own')), findsNothing, reason: '$own is not a row');
    }
    // rows the app has no feature for are not drawn
    expect(find.byKey(const ValueKey('nuo_me_row_tools')), findsNothing);
    expect(find.byKey(const ValueKey('nuo_me_row_rewards')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('nuo_me_row_bag')));
    expect(opened, ['bag']);
  });

  testWidgets('the rows with a picture of Naddy Star draw it (medals, store, tasks); the others their own icon', (tester) async {
    await _pump(tester);
    for (final id in ['medals', 'mall', 'daily_tasks']) {
      expect(find.descendant(of: find.byKey(ValueKey('nuo_me_row_$id')), matching: find.byIcon(Icons.circle)), findsNothing, reason: '$id draws the picture');
    }
    for (final id in ['bag', 'family']) {
      expect(find.descendant(of: find.byKey(ValueKey('nuo_me_row_$id')), matching: find.byIcon(Icons.circle)), findsOneWidget, reason: '$id draws its own icon');
    }
  });

  double flipOf(WidgetTester tester, String key) {
    final t = tester.widget<Transform>(find.ancestor(of: find.descendant(of: find.byKey(ValueKey(key)), matching: find.byKey(const ValueKey('nuo_me_card_art'))), matching: find.byType(Transform)).first);
    return t.transform.storage[0];
  }

  for (final (name, dir) in [('English (left to right)', TextDirection.ltr), ('Arabic (right to left)', TextDirection.rtl)]) {
    final rtl = dir == TextDirection.rtl;
    testWidgets('$name: the card pictures, the text, the art slots, the check-in icon and the identity are on their sides', (tester) async {
      await _pump(tester, dir: dir);
      final width = tester.view.physicalSize.width;
      double centre(String key) => tester.getCenter(find.byKey(ValueKey(key))).dx;
      bool atEnd(double x) => rtl ? x < width / 2 : x > width / 2;
      bool atStart(double x) => !atEnd(x);
      // the pictures are drawn left to right and flipped in right-to-left
      for (final card in ['nuo_me_wallet', 'nuo_me_vip', 'nuo_me_levels']) {
        expect(flipOf(tester, card), rtl ? -1 : 1, reason: '$card flipped only in RTL');
      }
      // wallet: the chest is at the start, so its text is at the end
      expect(atEnd(centre('nuo_me_coins')), isTrue, reason: 'the wallet text at the end');
      // VIP and the wealth level: the text at the start of the card, the art at the end of it
      final vip = tester.getRect(find.byKey(const ValueKey('nuo_me_vip')));
      final offRect = tester.getRect(find.byKey(const ValueKey('nuo_me_vip_off')));
      final art = tester.getCenter(find.byKey(const ValueKey('nuo_me_vip_art'))).dx;
      final cardMid = vip.center.dx;
      expect(rtl ? offRect.right > cardMid : offRect.left < cardMid, isTrue, reason: 'the VIP text at the start of the card');
      expect(rtl ? art < cardMid : art > cardMid, isTrue, reason: 'the lion at the end of the card');
      // VIP is the first card (start side of the row), the wealth level the second
      expect(atStart(centre('nuo_me_vip')), isTrue);
      expect(atEnd(centre('nuo_me_levels')), isTrue);
      // the check-in icon is at the end, the identity picture at the start
      expect(atEnd(centre('nuo_me_checkin')), isTrue, reason: 'the check-in icon at the end');
      expect(atStart(tester.getCenter(find.byType(ClipOval).first).dx), isTrue, reason: 'the picture at the start');
    });
  }

  Future<void> _firstCharge(WidgetTester tester, bool? value, {TextDirection dir = TextDirection.ltr}) async {
    Places.register(walletHasChargedPlace, PlaceEntry(id: 'w', feature: 'fake', data: {'value': ValueNotifier<bool?>(value)}));
    await _pump(tester, dir: dir);
  }

  group('the first-charge bubble reads wallet.has_charged', () {
    testWidgets('false: drawn, with its text', (tester) async {
      await _firstCharge(tester, false);
      expect(find.byKey(const ValueKey('nuo_me_first_charge')), findsOneWidget);
      expect(find.byKey(const ValueKey('nuo_me_first_charge_text')), findsOneWidget);
    });

    testWidgets('true: nothing', (tester) async {
      await _firstCharge(tester, true);
      expect(find.byKey(const ValueKey('nuo_me_first_charge')), findsNothing);
    });

    testWidgets('null (not loaded yet): nothing', (tester) async {
      Places.register(walletHasChargedPlace, PlaceEntry(id: 'w', feature: 'fake', data: {'value': ValueNotifier<bool?>(null)}));
      await _pump(tester);
      expect(find.byKey(const ValueKey('nuo_me_first_charge')), findsNothing);
    });

    testWidgets('the place is not registered: nothing', (tester) async {
      await _pump(tester);
      expect(find.byKey(const ValueKey('nuo_me_first_charge')), findsNothing);
    });

    testWidgets('it is flipped only in left to right, and sits over the wallet at the end', (tester) async {
      await _firstCharge(tester, false);
      double flip() => tester.widget<Transform>(find.ancestor(of: find.byKey(const ValueKey('nuo_me_first_charge_art')), matching: find.byType(Transform)).first).transform.storage[0];
      expect(flip(), -1, reason: 'drawn Arabic, flipped in LTR');
      expect(tester.getCenter(find.byKey(const ValueKey('nuo_me_first_charge'))).dx, greaterThan(195));
      await tester.pumpWidget(const SizedBox());
      Places.clear();
      await _firstCharge(tester, false, dir: TextDirection.rtl);
      expect(flip(), 1);
      expect(tester.getCenter(find.byKey(const ValueKey('nuo_me_first_charge'))).dx, lessThan(195));
    });
  });

  testWidgets('a long text (German) at 360 wide never goes under the lion or the shield', (tester) async {
    profileMenuEntries.clear();
    var order = 1;
    for (final (id, title) in const [('wallet', 'Wallet'), ('vip', 'Premium-Mitgliedschaft Exklusiv'), ('levels', 'Level')]) {
      profileMenuEntries.register(ProfileMenuEntry(id: id, order: order++, feature: 'fake', titleKey: title, iconBuilder: (_) => const Icon(Icons.circle), onTap: (_) {}));
    }
    for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, dir: dir, width: 360);
      for (final (card, art, texts) in [
        ('nuo_me_vip', 'nuo_me_vip_art', ['nuo_me_vip_off']),
        ('nuo_me_levels', 'nuo_me_wealth_art', ['nuo_me_level_zero']),
      ]) {
        final artRect = tester.getRect(find.byKey(ValueKey(art)));
        final cardRect = tester.getRect(find.byKey(ValueKey(card)));
        final rects = [for (final k in texts) tester.getRect(find.byKey(ValueKey(k))), tester.getRect(find.descendant(of: find.byKey(ValueKey(card)), matching: find.byType(FittedBox)).first)];
        for (final r in rects) {
          expect(dir == TextDirection.ltr ? r.right <= artRect.left + 0.5 : r.left >= artRect.right - 0.5, isTrue, reason: '$card text $r under the art $artRect ($dir)');
          expect(r.left >= cardRect.left - 0.5 && r.right <= cardRect.right + 0.5, isTrue, reason: '$card text inside the card');
        }
      }
    }
  });
}
