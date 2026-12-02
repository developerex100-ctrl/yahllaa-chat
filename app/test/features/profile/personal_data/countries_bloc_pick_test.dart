// What the countries bloc keeps for the country screens: the pick (what the full list sends, and what a new read of the world list leaves alone).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/personal_data/data/model/country_model.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_countries_uc.dart';
import 'package:general/src/features/profile/personal_data/presentation/bloc/countries_bloc.dart';

const _egypt = CountryModel(id: 1, name: 'Egypt');

class _World implements FetchCountriesUc {
  @override
  dynamic noSuchMethod(Invocation i) => null;

  @override
  ResultFuture<BaseResponse<List<CountryModel>>> call() async => const Right(BaseResponse<List<CountryModel>>(
        success: true,
        message: '',
        data: [_egypt, CountryModel(id: 2, name: 'Iceland')],
      ));
}

void main() {
  late CountriesBloc bloc;

  setUp(() {
    bloc = CountriesBloc(_World());
  });
  tearDown(() => bloc.close());

  group('the pick', () {
    test('a country picked in the list is the pick, with its id', () async {
      bloc.add(const SelectedCountryEvent(countryId: '1', countryEntity: _egypt));
      await pumpEventQueue();

      expect(bloc.state.countryEntity, _egypt);
      expect(bloc.state.countryId, '1');
    });

    test('the Recommended entry of the full list clears the pick', () async {
      bloc.add(const SelectedCountryEvent(countryId: '1', countryEntity: _egypt));
      bloc.add(const SelectedCountryEvent(countryId: '', isNullCountry: true));
      await pumpEventQueue();

      expect(bloc.state.countryEntity, isNull);
      expect(bloc.state.countryId, '');
    });

    test('reading the world list again leaves the pick as it is', () async {
      bloc.add(const SelectedCountryEvent(countryId: '1', countryEntity: _egypt));
      bloc.add(const FetchCountriesEvent(isLoading: false));
      await pumpEventQueue();

      expect(bloc.state.requestState, RequestState.loaded);
      expect(bloc.state.countries, hasLength(2));
      expect(bloc.state.countryEntity, _egypt);
      expect(bloc.state.countryId, '1');
    });
  });

  test('the country feature keeps no country strip of the home (only the rooms and the themes drew it, both closed)', () {
    final words = RegExp(r'HomeCountries|homeCountries|load_categories|refresh_categories|CountryCategor|countries/categories');
    final hits = [
      for (final f in Directory('lib/src/features/profile').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        if (words.hasMatch(f.readAsStringSync())) f.path,
    ];
    expect(hits, isEmpty);
  });
}
