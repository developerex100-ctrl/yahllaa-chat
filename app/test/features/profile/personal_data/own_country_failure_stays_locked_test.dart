import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/personal_data/data/model/country_model.dart';
import 'package:general/src/features/profile/personal_data/data/model/my_country_model.dart';
import 'package:general/src/features/profile/personal_data/domain/country_repository.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_countries_uc.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_my_country_uc.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/set_my_country_uc.dart';
import 'package:general/src/features/profile/personal_data/presentation/bloc/my_country_cubit.dart';

class _Repo extends Fake implements UserCountryRepository {
  @override
  ResultFuture<BaseResponse<List<CountryModel>>> fetchCountries() async => Right(BaseResponse(
        success: true,
        message: '',
        data: [CountryModel.fromJson(const {'id': 818, 'name': 'Egypt', 'e_name': 'Egypt', 'iso': 'EG'})],
      ));

  @override
  ResultFuture<BaseResponse<MyCountryModel>> fetchMyCountry(String? region) async => const Left(NetworkExceptions());
}

/// The answer about the person's own country failed (offline, 5xx): it was swallowed and the rows opened as if the country could change,
/// even when the server had locked it. Now they stay locked, the screen has the reason for a retry; sign-up (nothing to protect) opens them.
void main() {
  MyCountryCubit cubit() {
    final r = _Repo();
    return MyCountryCubit(FetchCountriesUc(r), FetchMyCountryUc(r), SetMyCountryUc(r));
  }

  test('a failed own-country answer leaves the rows locked and says why', () async {
    final c = cubit();
    await c.load();
    expect(c.state.loadState, RequestState.loaded);
    expect(c.state.mineLoaded, isFalse);
    expect(c.state.mineFailed, isTrue);
    await c.close();
  });

  test('sign-up asks without locking: the rows open', () async {
    final c = cubit();
    await c.load(lockOnFailure: false);
    expect(c.state.mineLoaded, isTrue);
    expect(c.state.mineFailed, isFalse);
    await c.close();
  });
}
