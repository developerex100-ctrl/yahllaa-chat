// The "tell us about yourself" screen is the profile's: the base's first-entry place holds it, and it asks only what the server lists as missing
// (`missing`: name, photo, birthday, gender, country). the photo is asked and required while it is missing.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/first_info_gate.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/domain/profile_use_case/add_info_uc.dart';
import 'package:general/src/features/profile/first_info/bloc/add_information_bloc.dart';
import 'package:general/src/features/profile/first_info/first_info_places.dart';
import 'package:general/src/features/profile/first_info/first_info_setup.dart';
import 'package:general/src/features/profile/first_info/view/add_information_page.dart';

class _NoUc implements ProfileAddInfoUc {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  late AddInformationBloc bloc;

  setUp(() {
    Places.clear();
    bloc = AddInformationBloc(addInfoUc: _NoUc());
    GetIt.instance.registerSingleton<AddInformationBloc>(bloc);
  });

  tearDown(() async {
    await bloc.close();
    Places.clear();
    await GetIt.instance.reset();
  });

  Future<void> pumpPage(WidgetTester tester, List<String> missing) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: BlocProvider<AddInformationBloc>.value(value: bloc, child: AddInformationPage(missing: missing)),
      ),
    ));
    await tester.pump();
  }

  testWidgets('the photo tile is there while the photo is missing, and not when it is not', (tester) async {
    await pumpPage(tester, const ['photo', 'gender']);
    expect(find.byKey(const ValueKey('first_info_photo')), findsOneWidget);

    await pumpPage(tester, const ['gender']);
    expect(find.byKey(const ValueKey('first_info_photo')), findsNothing);
  });

  testWidgets('a feature field is shown only while its name is missing', (tester) async {
    Places.register(
      profileInfoFieldsPlace,
      PlaceEntry(id: 'birthday', feature: 'fake', data: {
        'builder': ((BuildContext c, Map<String, Object?> args) => const Text('birthday field')) as PlaceWidgetBuilder,
      }),
    );
    await pumpPage(tester, const ['birthday']);
    expect(find.text('birthday field'), findsOneWidget);

    await pumpPage(tester, const ['photo']);
    expect(find.text('birthday field'), findsNothing);
  });

  testWidgets('with the photo missing and none picked, submit does not call the server', (tester) async {
    bloc.add(const UsernameEvent(name: 'Sara'));
    await pumpPage(tester, const ['photo']);
    await tester.tap(find.text(StringManager.submit.tr()));
    await tester.pump();
    expect(bloc.state.requestState, RequestState.idle);
  });

  test('the profile fills the base first-entry place with the screen', () async {
    await GetIt.instance.reset();
    registerFirstInfoDependencies(GetIt.instance);
    expect(Places.entries(firstInfoPlace), isNotEmpty);
    expect(Places.entries(firstInfoPrefillPlace), isNotEmpty);
  });

  test('a sign-in handing over its provider data reaches the form: Places.call(firstInfoPrefillPlace) fills the bloc state', () async {
    await GetIt.instance.reset();
    GetIt.instance.registerSingleton<ProfileAddInfoUc>(_NoUc());
    registerFirstInfoDependencies(GetIt.instance);
    final formBloc = GetIt.instance<AddInformationBloc>();

    final answer = await Places.call(firstInfoPrefillPlace, {
      'thirdParty': {'data': {'name': 'Sara'}, 'type': 'google', 'isAgeNotComplete': false},
    });
    await Future<void>.delayed(Duration.zero);

    expect(answer, {'ok': true});
    expect(formBloc.state.kThirdPartyEntity, isNotNull);
    expect(formBloc.state.kThirdPartyEntity!.type, 'google');
    expect(formBloc.state.kThirdPartyEntity!.data, {'name': 'Sara'});

    final before = formBloc.state;
    await Places.call(firstInfoPrefillPlace, {'thirdParty': null});
    await Future<void>.delayed(Duration.zero);
    expect(identical(formBloc.state, before), isTrue, reason: 'nothing to prefill: the state is not touched');
  });
}
