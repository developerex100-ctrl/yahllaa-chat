import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/personal_data/country_routes.dart';
import 'package:general/src/features/profile/personal_data/presentation/bloc/countries_bloc.dart';
import 'package:general/src/features/profile/profile_module.dart';

class _Countries extends Fake implements CountriesBloc {
  final events = <CountriesEvent>[];
  @override
  void add(CountriesEvent event) => events.add(event);
}

class _Uc1 extends Fake implements FetchMyDataUseCase {}

class _Uc2 extends Fake implements FetchUserDataUseCase {}

class _UserBloc extends FetchUserDataBloc {
  _UserBloc(MyDataModel me) : super(_Uc1(), _Uc2()) {
    // ignore: invalid_use_of_visible_for_testing_member
    emit(state.copyWith(userEntity: me));
  }
}

/// The start also asks where the device is (the IP lookup, fire and forget). A test has no API host to refresh the request
/// headers with, so that lookup ends in an error nobody awaits; it is caught here so the start itself can be judged.
Future<void> startProfile(WidgetTester tester) async {
  final lookupErrors = <Object>[];
  await runZonedGuarded(() async {
    await ProfileModule().onAppStart();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  }, (e, _) => lookupErrors.add(e));
  expect(lookupErrors.every((e) => e is ArgumentError), isTrue, reason: '$lookupErrors');
}

/// The app starts the profile (the country the account must pick when the server asks for it) and tells it when the
/// language changes (the names of the countries come from the server per language).
void main() {
  tearDown(() async {
    await GetIt.instance.reset();
    const MyDataModel().clearInstance();
  });

  test('a language change reads the countries again', () async {
    final countries = _Countries();
    if (GetIt.instance.isRegistered<CountriesBloc>()) GetIt.instance.unregister<CountriesBloc>();
    GetIt.instance.registerSingleton<CountriesBloc>(countries);

    await ProfileModule().onLanguageChanged('ar');

    expect(countries.events.whereType<FetchCountriesEvent>(), hasLength(1));
  });

  testWidgets('the start opens the forced country screen when the server says country_required', (tester) async {
    final opened = <RouteSettings>[];
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navKey,
      onGenerateRoute: (s) {
        opened.add(s);
        return MaterialPageRoute<bool>(settings: s, builder: (_) => const SizedBox());
      },
    ));
    GetIt.instance.registerSingleton<FetchUserDataBloc>(
      _UserBloc(MyDataModel.fromJson(const {'id': 1, 'country_required': true})),
    );
    opened.clear();

    await startProfile(tester);
    await tester.pump();

    final route = opened.singleWhere((r) => r.name == UserCountryRoutes.countriesScreen);
    expect((route.arguments! as Map)['forced'], isTrue);
  });

  testWidgets('the start opens nothing for an account that has its country', (tester) async {
    final opened = <RouteSettings>[];
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navKey,
      onGenerateRoute: (s) {
        opened.add(s);
        return MaterialPageRoute<bool>(settings: s, builder: (_) => const SizedBox());
      },
    ));
    GetIt.instance.registerSingleton<FetchUserDataBloc>(_UserBloc(MyDataModel.fromJson(const {'id': 1})));
    opened.clear();

    await startProfile(tester);
    await tester.pump();

    expect(opened, isEmpty);
  });
}
