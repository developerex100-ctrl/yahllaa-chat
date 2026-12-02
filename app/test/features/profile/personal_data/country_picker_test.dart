// One country system: the catalog is read in the app's language, a new user
// starts on the server's suggestion, an account that already has a country
// keeps it, and the choice is stored through PUT me/country.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/personal_data/data/model/country_model.dart';
import 'package:general/src/features/profile/personal_data/domain/country_repository.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_countries_uc.dart';
import 'package:general/src/features/profile/personal_data/data/model/my_country_model.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_my_country_uc.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/set_my_country_uc.dart';
import 'package:general/src/features/profile/personal_data/presentation/bloc/my_country_cubit.dart';

class _Repo extends Fake implements UserCountryRepository {
  _Repo({this.current, this.suggested, this.failSave = false});

  final CountryModel? current;
  final CountryModel? suggested;
  final bool failSave;
  String? regionSeen;
  int? saved;

  static const eg = CountryModel(id: 1, name: 'Egypt', iso: 'EG');
  static const tr = CountryModel(id: 2, name: 'Turkey', iso: 'TR');
  static const ae = CountryModel(id: 3, name: 'Algeria', iso: 'DZ');

  @override
  ResultFuture<BaseResponse<List<CountryModel>>> fetchCountries() async =>
      const Right(BaseResponse(success: true, message: '', data: [eg, tr, ae]));

  @override
  ResultFuture<BaseResponse<MyCountryModel>> fetchMyCountry(
      String? region) async {
    regionSeen = region;
    return Right(BaseResponse(
      success: true,
      message: '',
      data: MyCountryModel(country: current, suggested: suggested),
    ));
  }

  @override
  ResultFuture<BaseResponse<MyCountryModel>> setMyCountry(int id) async {
    if (failSave) return const Left(BadRequest('nope'));
    saved = id;
    return const Right(BaseResponse(success: true, message: 'ok', data: null));
  }
}

MyCountryCubit _cubit(_Repo repo) => MyCountryCubit(
    FetchCountriesUc(repo), FetchMyCountryUc(repo), SetMyCountryUc(repo));

void main() {
  late Directory tmp;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tmp = await Directory.systemTemp.createTemp('appgo_country_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  Future<void> language(String code) =>
      Hive.box(KeysManager.USER_BOX).put(KeysManager.LANG_CODE_KEY, code);

  group('the catalog name follows the app language', () {
    final json = {
      'id': 1,
      'name': 'مصر',
      'e_name': 'Egypt',
      'iso': 'EG',
      'translations': {'en': 'Egypt', 'tr': 'Mısır'},
    };

    test('the app language wins', () async {
      await language('tr');
      expect(CountryModel.fromJson(json).name, 'Mısır');
    });

    test('a language the country has no name in falls back to English',
        () async {
      await language('hi');
      expect(CountryModel.fromJson(json).name, 'Egypt');
    });

    test('a payload without translations keeps the server name', () async {
      await language('tr');
      expect(
        CountryModel.fromJson(const {'id': 1, 'name': 'Mısır', 'iso': 'EG'}).name,
        'Mısır',
      );
    });
  });

  group('MyCountryCubit', () {
    test('no country yet: starts on the suggestion and sends the region',
        () async {
      final repo = _Repo(suggested: _Repo.tr);
      final cubit = _cubit(repo);
      await cubit.load(region: 'TR');

      expect(repo.regionSeen, 'TR');
      expect(cubit.state.loadState, RequestState.loaded);
      expect(cubit.state.selectedId, 2);
      expect(cubit.state.savedId, isNull);
      expect(cubit.state.countries.map((c) => c.name),
          ['Algeria', 'Egypt', 'Turkey']);
    });

    test('an account that has a country keeps it over the suggestion',
        () async {
      final cubit = _cubit(_Repo(current: _Repo.eg, suggested: _Repo.tr));
      await cubit.load();
      expect(cubit.state.selectedId, 1);
      expect(cubit.state.savedId, 1);
    });

    test('save stores the picked country', () async {
      final repo = _Repo(suggested: _Repo.tr);
      final cubit = _cubit(repo);
      await cubit.load();
      cubit.select(3);

      expect(await cubit.save(), isTrue);
      expect(repo.saved, 3);
      expect(cubit.state.savedId, 3);
    });

    test('a refused save reports it and stores nothing', () async {
      final cubit = _cubit(_Repo(suggested: _Repo.tr, failSave: true));
      await cubit.load();

      expect(await cubit.save(), isFalse);
      expect(cubit.state.saveState, RequestState.error);
      expect(cubit.state.savedId, isNull);
    });

    test('nothing picked and nothing suggested: save does nothing', () async {
      final repo = _Repo();
      final cubit = _cubit(repo);
      await cubit.load();

      expect(await cubit.save(), isFalse);
      expect(repo.saved, isNull);
    });
  });
}
