// The invitation row in the themes: where asri draws it, what it reads,
// that zujaji shows it once (quick tile), and that the per-user
// `show_invite_code` switch hides it.

import 'package:general/src/core/base/user_fields.dart';
import 'package:general/src/features/payment_gateways/charge_agency_strings.dart';
import 'package:general/src/features/profile/me_looks/me_strings.dart';
import 'package:general/src/features/invitation/invitation_strings.dart';
import 'package:general/src/features/invitation/invitation_assets.dart';
import 'package:general/src/features/profile/me_looks/me_assets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/app_modules.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/constants/string_manager.dart';
import 'package:general/src/core/index.dart'
    show RequestState, MyDataModel, ConstantsManager, Routes, ImageWidget, AssetsManager;
import 'package:general/src/features/invitation/invitation_module.dart';
import 'package:general/src/features/customer_service/customer_service_module.dart' show supportMenuEntry;
import 'package:general/src/features/customer_service/customer_service_strings.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/features/wallet/domain/use_case/my_store_use_case.dart';
import 'package:general/src/features/wallet/presentation/bloc/my_store/my_store_bloc.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/me_looks/grid/grid_menu.dart';
import 'package:general/src/features/profile/me_looks/chips/chips_menu_list.dart';
import 'package:general/src/features/profile/me_looks/chips/chips_quick_grid.dart';
import 'package:general/src/features/payment_gateways/charge_agency_module.dart' show chargeAgencyMenuEntry;
import 'package:get_it/get_it.dart';

class _A implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _B implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _S implements MyStoreUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Bloc extends FetchUserDataBloc {
  _Bloc(bool showInvite) : super(_A(), _B()) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(
      reqState: RequestState.loaded,
      userEntity: MyDataModel(extras: UserExtras({'show_invite_code': showInvite})),
    ));
  }
}

void _install({required bool showInvite}) {
  GetIt.instance.registerSingleton<FetchUserDataBloc>(_Bloc(showInvite));
  GetIt.instance.registerSingleton<MyStoreBloc>(
      MyStoreBloc(getMyStoreUseCase: _S()));
  profileMenuEntries.register(chargeAgencyMenuEntry);
  profileMenuEntries.register(supportMenuEntry);
  for (final m in appModules) {
    if (m is InvitationModule) m.registerDependencies(GetIt.instance);
  }
}

Widget _app(Widget home, List<String> opened) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: home,
        onGenerateRoute: (s) {
          opened.add(s.name ?? '');
          return MaterialPageRoute(
              settings: s, builder: (_) => const Text('ROUTE-OPENED'));
        },
      ),
    );

void _ignoreOverflow() {
  final prev = FlutterError.onError;
  FlutterError.onError = (d) {
    if (d.exceptionAsString().contains('overflowed')) return;
    prev?.call(d);
  };
  addTearDown(() => FlutterError.onError = prev);
}

List<String> _texts(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? '')
    .toList();

Future<void> _pumpGrid(WidgetTester tester, List<String> opened) async {
  _ignoreOverflow();
  tester.view.physicalSize = const Size(1200, 6000);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(
      const Scaffold(
          body: SingleChildScrollView(
              child: GridMenuGrid(data: MyDataModel(extras: UserExtras({'show_invite_code': true}))))),
      opened));
  await tester.pump();
}

void main() {
  setUp(() {
    MyDataModel.updateExtras({'user_types': [3]}); // shows the charge-agency row
  });

  tearDown(() async {
    const MyDataModel().clearInstance();
    profileMenuEntries.clear();
    await GetIt.instance.reset();
  });

  group('asri', () {
    testWidgets('draws the invitation row right after charge agency',
        (tester) async {
      _install(showInvite: true);
      await _pumpGrid(tester, <String>[]);

      final t = _texts(tester);
      final charge = t.indexOf(ChargeAgencyStrings.chargeAgency);
      final invite = t.indexOf(MeStrings.inviteFriendsTitle);
      final next = t.indexOf(CustomerServiceStrings.helpCenter);
      expect(charge, isNonNegative);
      expect(invite, charge + 1);
      expect(next, invite + 1);
    });

    testWidgets('words the row "Invite friends", not the entry title',
        (tester) async {
      _install(showInvite: true);
      await _pumpGrid(tester, <String>[]);

      expect(find.text('Invite friends'), findsOneWidget);
      expect(find.text(InvitationStrings.invitation), findsNothing);
    });

    testWidgets('draws the share icon (icMeInvitation), not the classic envelope',
        (tester) async {
      _install(showInvite: true);
      await _pumpGrid(tester, <String>[]);

      final images = tester
          .widgetList<ImageWidget>(find.byType(ImageWidget))
          .map((w) => w.image);
      expect(images, contains(MeAssets.icMeInvitation));
      expect(images, isNot(contains(InvitationAssets.inviteCode)));
    });

    testWidgets('show_invite_code false hides the row', (tester) async {
      _install(showInvite: false);
      await _pumpGrid(tester, <String>[]);

      expect(find.text('Invite friends'), findsNothing);
      expect(find.text(ChargeAgencyStrings.chargeAgency), findsOneWidget);
    });
  });

  group('zujaji', () {
    Future<void> pump(WidgetTester tester) async {
      _ignoreOverflow();
      tester.view.physicalSize = const Size(1200, 6000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      const data = MyDataModel(extras: UserExtras({'show_invite_code': true}));
      await tester.pumpWidget(_app(
          const Scaffold(
              body: SingleChildScrollView(
                  child: Column(children: [
            ChipsQuickGrid(data: data),
            ChipsMenuList(data: data),
          ]))),
          <String>[]));
      await tester.pump();
    }

    testWidgets('shows the invitation as one quick tile, no duplicate row',
        (tester) async {
      _install(showInvite: true);
      await pump(tester);

      expect(find.text(MeStrings.inviteFriendsTitle), findsOneWidget);
      expect(find.text(InvitationStrings.invitation), findsNothing);
    });

    testWidgets('show_invite_code false hides the tile', (tester) async {
      _install(showInvite: false);
      await pump(tester);

      expect(find.text(MeStrings.inviteFriendsTitle), findsNothing);
      expect(find.text(InvitationStrings.invitation), findsNothing);
    });
  });
}
