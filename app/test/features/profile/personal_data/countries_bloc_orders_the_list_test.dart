// rami, 2.0.6: a mutation that removed `sortedByCountryName` from `CountriesBloc` survived. The server lists the countries newest first; the bloc
// hands the picker the list A to Z in the name the person reads.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/personal_data/data/model/country_model.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_countries_uc.dart';
import 'package:general/src/features/profile/personal_data/presentation/bloc/countries_bloc.dart';

class _Newest implements FetchCountriesUc {
  @override
  dynamic noSuchMethod(Invocation i) => null;

  @override
  ResultFuture<BaseResponse<List<CountryModel>>> call() async => const Right(BaseResponse<List<CountryModel>>(
        success: true,
        message: '',
        data: [
          CountryModel(id: 1, name: 'مصر'),
          CountryModel(id: 2, name: 'آيسلندا'),
          CountryModel(id: 3, name: 'أذربيجان'),
        ],
      ));
}


void main() {
  test('the picker list comes out A to Z in the name the person reads, ', () async {
    final bloc = CountriesBloc(_Newest());
    bloc.add(const FetchCountriesEvent(isLoading: false));
    await bloc.stream.firstWhere((s) => s.requestState == RequestState.loaded);

    expect(bloc.state.countries.map((c) => c.name), ['أذربيجان', 'آيسلندا', 'مصر']);
    await bloc.close();
  });
}

