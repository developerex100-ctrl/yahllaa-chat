import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/personal_data/country_strings.dart';
import 'package:general/src/features/profile/personal_data/data/model/country_model.dart';
import 'package:general/src/features/profile/personal_data/data/model/my_country_model.dart';
import 'package:general/src/features/profile/personal_data/domain/country_repository.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_countries_uc.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_my_country_uc.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/set_my_country_uc.dart';
import 'package:general/src/features/profile/personal_data/presentation/bloc/my_country_cubit.dart';
import 'package:general/src/features/profile/personal_data/presentation/country_page.dart';

class _Repo extends Fake implements UserCountryRepository {
  _Repo({required this.catalogAfter, this.mineAfter, this.mineTakes, this.mine});

  /// The own-country answer; the default is a free user with a suggestion (Saudi Arabia).
  final Map<String, dynamic>? mine;
  final Duration catalogAfter;
  final Future<void>? mineAfter;

  /// How long the own-country answer takes from the moment it is asked (so asking it late makes it land late).
  final Duration? mineTakes;

  @override
  ResultFuture<BaseResponse<List<CountryModel>>> fetchCountries() async {
    await Future<void>.delayed(catalogAfter);
    return Right(
      BaseResponse(
        success: true,
        message: '',
        data: [
          CountryModel.fromJson(const {
            'id': 818,
            'name': 'Egypt',
            'e_name': 'Egypt',
            'iso': 'EG',
          }),
          CountryModel.fromJson(const {
            'id': 682,
            'name': 'Saudi Arabia',
            'e_name': 'Saudi Arabia',
            'iso': 'SA',
          }),
        ],
      ),
    );
  }

  @override
  ResultFuture<BaseResponse<MyCountryModel>> fetchMyCountry(
    String? region,
  ) async {
    if (mineTakes != null) await Future<void>.delayed(mineTakes!);
    await mineAfter;
    return Right(
      BaseResponse(
        success: true,
        message: '',
        data: MyCountryModel.fromJson(
          mine ??
              const {
                'suggested': {'id': 682, 'iso': 'SA', 'name': 'Saudi Arabia'},
                'mode': 'user',
                'editable': true,
              },
        ),
      ),
    );
  }
}

MyCountryCubit _cubit(_Repo r) =>
    MyCountryCubit(FetchCountriesUc(r), FetchMyCountryUc(r), SetMyCountryUc(r));

/// The country list of the sign-up form asks the catalog and the person's own country at the same time (two answers one after the other
/// doubled the wait), and draws the list as soon as the catalog is here, without waiting for the own country.
///
/// Mutation: ask them one after the other again (await the catalog before starting the own-country call) and the first case fails.
void main() {
  test(
    'both answers take 300ms: the list is ready at 300ms of fake time, not 600',
    () {
      // fake time: a busy machine cannot stretch the wait, and the moment is exact
      fakeAsync((fa) {
        final repo = _Repo(
          catalogAfter: const Duration(milliseconds: 300),
          mineTakes: const Duration(milliseconds: 300),
        );
        final cubit = _cubit(repo);
        var done = false;
        cubit.load().then((_) => done = true);
        fa.elapse(const Duration(milliseconds: 299));
        expect(done, isFalse, reason: 'neither answer is here yet');
        fa.elapse(const Duration(milliseconds: 1));
        expect(done, isTrue, reason: 'both were asked at once, so both are here at 300ms');
        expect(cubit.state.loadState, RequestState.loaded);
        expect(
          cubit.state.selectedId,
          682,
          reason: 'the suggestion is still pre-selected',
        );
        cubit.close();
        fa.flushMicrotasks();
      });
    },
  );

  test(
    'the own-country call never answers: the list is drawn anyway',
    () async {
      final never = Completer<void>();
      final cubit = _cubit(
        _Repo(catalogAfter: Duration.zero, mineAfter: never.future),
      );
      unawaited(cubit.load());
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(cubit.state.loadState, RequestState.loaded);
      expect(cubit.state.countries.map((c) => c.id), containsAll([818, 682]));
      await cubit.close();
    },
  );

  test(
    'a country picked before the own-country answer arrives is kept',
    () async {
      final late = Completer<void>();
      final cubit = _cubit(
        _Repo(catalogAfter: Duration.zero, mineAfter: late.future),
      );
      unawaited(cubit.load());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      cubit.select(818);
      late.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(cubit.state.selectedId, 818);
      await cubit.close();
    },
  );

  const locked = {
    'country': {'id': 818, 'iso': 'EG', 'name': 'Egypt'},
    'mode': 'auto',
    'editable': false,
  };

  test(
    'the own country turns out locked: the choice goes back to it and a save says so',
    () async {
      final late = Completer<void>();
      final cubit = _cubit(
        _Repo(
          catalogAfter: Duration.zero,
          mineAfter: late.future,
          mine: locked,
        ),
      );
      unawaited(cubit.load());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      cubit.select(682);
      late.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(cubit.state.editable, isFalse);
      expect(
        cubit.state.selectedId,
        818,
        reason: 'the tapped Saudi Arabia is not kept',
      );
      expect(await cubit.save(), isFalse);
      expect(cubit.state.message, UserCountryStrings.notEditable.tr());
      expect(cubit.state.message, isNotEmpty);
      await cubit.close();
    },
  );

  test('nothing is pickable until the own-country answer is here', () async {
    final late = Completer<void>();
    final cubit = _cubit(
      _Repo(catalogAfter: Duration.zero, mineAfter: late.future),
    );
    unawaited(cubit.load());
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(cubit.state.loadState, RequestState.loaded);
    expect(cubit.state.mineLoaded, isFalse);
    late.complete();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(cubit.state.mineLoaded, isTrue);
    await cubit.close();
  });

  testWidgets(
    'the list rows do not take a tap before the own-country answer, then they do',
    (tester) async {
      await di.reset();
      final late = Completer<void>();
      final repo = _Repo(catalogAfter: Duration.zero, mineAfter: late.future);
      di.registerFactory<MyCountryCubit>(() => _cubit(repo));
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(375, 812),
          builder:
              (_, __) =>
                  const MaterialApp(home: CountryPickerPage(pickOnly: true)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Egypt'));
      await tester.pump();
      expect(
        find.byIcon(Icons.check_circle),
        findsNothing,
        reason: 'no row was picked by that tap',
      );
      late.complete();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Egypt'));
      await tester.pump();
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    },
  );
}
