import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/agency/data/model/search_user_agency_model.dart';
import 'package:general/src/features/agency/domain/base_repository/agency_base_repository.dart';
import 'package:general/src/features/agency/domain/use_case/search_user_agency_uc.dart';
import 'package:general/src/features/agency/presentation/host_agency/bloc/search_manager/search_user_agency_bloc.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/withdraw/dollars_view.dart';
import 'package:get_it/get_it.dart';

/// The agency wallet draws each searched shipping agency through core's ShippingAgentCards (payment owns the card).
/// A build whose card is not provided draws nothing; a provided one gets the agent map and the tap callback.
class _Repo implements AgencyBaseRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #searchUserAgency) {
      return Future.value(Right<NetworkExceptions, BaseResponse<MainResponseModel>>(BaseResponse(
        success: true,
        message: 'ok',
        data: MainResponseModel(agency: [
          Agency.fromJson({'id': 7, 'name': 'Agent7', 'image': 'a.png', 'owner': {'id': 3, 'name': 'Owner3'}}),
        ], user: const []),
      )));
    }
    throw UnimplementedError('${invocation.memberName}');
  }
}

class _FakeCards {
  final List<Map<String, dynamic>> seen = [];
  VoidCallback? lastTap;

  PlaceEntry get entry => PlaceEntry(id: 'charge_agency', data: {
        'builder': (BuildContext context, Map<String, Object?> args) {
          final agent = Map<String, dynamic>.from(args['agent'] as Map);
          seen.add(agent);
          lastTap = args['onTransfer'] as VoidCallback;
          return Text('card:${agent['name']}');
        },
      });
}

void main() {
  late SearchUserAgencyBloc bloc;

  setUp(() async {
    final di = GetIt.instance;
    await di.reset();
    bloc = SearchUserAgencyBloc(SearchUserAgencyUc(_Repo()));
    di.registerSingleton<SearchUserAgencyBloc>(bloc);
  });

  tearDown(() async {
    Places.clear();
    await GetIt.instance.reset();
  });

  Future<void> pumpList(WidgetTester tester) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
      home: Scaffold(
        body: UserTypeContentWidget(
          userType: ValueNotifier<int>(0),
          agencyIdController: TextEditingController(),
          userIdController: TextEditingController(),
          amountController: TextEditingController(),
          onPressedTransfer: () {},
          isDollarsValue: false,
        ),
      ),
    )));
    bloc.add(const SearchAgencyEvent(id: '7'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('the provided card is drawn with the agent map', (tester) async {
    final cards = _FakeCards();
    Places.register('charge.shipping_cards', cards.entry);

    await pumpList(tester);

    expect(find.text('card:Agent7'), findsOneWidget);
    expect(cards.seen.single['id'], 7);
    expect(cards.seen.single['owner_name'], 'Owner3');
    expect(cards.lastTap, isNotNull);
  });

  testWidgets('without a provided card nothing is drawn', (tester) async {
    Places.clear();

    await pumpList(tester);

    expect(find.textContaining('card:'), findsNothing);
  });
}
