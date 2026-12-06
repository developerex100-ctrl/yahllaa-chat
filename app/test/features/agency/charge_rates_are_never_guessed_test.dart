// The unified send flow (self / user / agency) prices every transfer from ONE
// call: `GET agencies/charge-rates`. The entity's contract is that an
// unconfigured rate stays null — the UI must show a fallback, never a number
// the client made up — while a missing `enabled` flag keeps the target open,
// matching the server default.
//
// These tests pin the parsing of that payload and the bloc's transitions, since
// the confirmation dialog re-reads the rates right before the user confirms.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/agency/data/model/charge_rates_model.dart';
import 'package:general/src/features/agency/domain/base_repository/agency_base_repository.dart';
import 'package:general/src/features/agency/domain/use_case/get_charge_rates_use_case.dart';
import 'package:general/src/features/agency/presentation/host_agency/bloc/charge_rates/charge_rates_bloc.dart';
import 'package:general/src/features/agency/presentation/host_agency/bloc/charge_rates/charge_rates_event.dart';
import 'package:general/src/features/agency/presentation/host_agency/bloc/charge_rates/charge_rates_state.dart';

void main() {
  group('ChargeRatesModel.fromJson', () {
    test('rates arrive as numbers or numeric strings and keep their value', () {
      final model = ChargeRatesModel.fromJson(const {
        'rates': {'self': 1.5, 'user': '2.25', 'agency': 3},
        'minimums': {'self': '10', 'user': 20, 'agency': '30.5'},
        'balance_usd': '99.75',
      });

      expect(model.rates.forType('self'), 1.5);
      expect(model.rates.forType('user'), 2.25);
      expect(model.rates.forType('agency'), 3);
      expect(model.minimums.forType('agency'), 30.5);
      expect(model.balanceUsd, 99.75);
    });

    test('an unconfigured rate is null, never a guessed number', () {
      final model = ChargeRatesModel.fromJson(const {
        'rates': {'self': null, 'user': 'not-a-number'},
      });

      expect(model.rates.self, isNull);
      expect(model.rates.user, isNull);
      expect(model.rates.agency, isNull,
          reason: 'a key the server did not send is not a price');
      expect(model.balanceUsd, isNull);
    });

    test('a target is closed only when the server explicitly says so', () {
      final model = ChargeRatesModel.fromJson(const {
        'enabled': {'self': 0, 'user': 'false'},
        'withdraw_window_open': '0',
      });

      expect(model.enabled.forType('self'), isFalse);
      expect(model.enabled.forType('user'), isFalse);
      expect(model.enabled.forType('agency'), isTrue,
          reason: 'a missing flag must default to the server default (open)');
      expect(model.withdrawWindowOpen, isFalse);
    });

    test('an unknown target type reads the user slot', () {
      final model = ChargeRatesModel.fromJson(const {
        'rates': {'self': 1, 'user': 7, 'agency': 9},
      });

      expect(model.rates.forType('something-new'), 7);
    });
  });

  group('ChargeRatesBloc', () {
    test('a successful fetch goes loading -> loaded with the parsed rates',
        () async {
      final rates = ChargeRatesModel.fromJson(const {
        'rates': {'self': 2, 'user': 3, 'agency': 4},
        'balance_usd': 12,
      });
      final bloc = _bloc(Right(_ok(rates)));
      final states = <ChargeRatesState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const GetChargeRatesEvent());
      await _settle();

      expect(states.map((s) => s.reqState).toList(),
          [RequestState.loading, RequestState.loaded]);
      expect(states.last.data, rates);
      expect(states.last.data!.rates.forType('agency'), 4);

      await sub.cancel();
      await bloc.close();
    });

    test('a server error keeps no data and carries the server message',
        () async {
      final bloc = _bloc(const Left(BadRequest('rates are not configured')));
      final states = <ChargeRatesState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const GetChargeRatesEvent());
      await _settle();

      expect(states.last.reqState, RequestState.error);
      expect(states.last.message, 'rates are not configured');
      expect(states.last.data, isNull);

      await sub.cancel();
      await bloc.close();
    });

    test('no connection is reported as offline, not as a server error',
        () async {
      final bloc = _bloc(const Left(NoInternetConnection()));
      final states = <ChargeRatesState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const GetChargeRatesEvent());
      await _settle();

      expect(states.last.reqState, RequestState.offline);

      await sub.cancel();
      await bloc.close();
    });
  });
}

BaseResponse<ChargeRatesModel> _ok(ChargeRatesModel data) =>
    BaseResponse<ChargeRatesModel>(success: true, message: '', data: data);

ChargeRatesBloc _bloc(
        Either<NetworkExceptions, BaseResponse<ChargeRatesModel>> result) =>
    ChargeRatesBloc(
      getChargeRatesUseCase: GetChargeRatesUseCase(
        repository: _FakeAgencyRepository(result),
      ),
    );

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _FakeAgencyRepository implements AgencyBaseRepository {
  _FakeAgencyRepository(this.chargeRates);

  final Either<NetworkExceptions, BaseResponse<ChargeRatesModel>> chargeRates;

  @override
  ResultFuture<BaseResponse<ChargeRatesModel>> getChargeRates() async =>
      chargeRates;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
