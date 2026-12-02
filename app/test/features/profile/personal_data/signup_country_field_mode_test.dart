import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/personal_data/add_info_country_field.dart';
import 'package:general/src/features/profile/personal_data/data/model/my_country_model.dart';
import 'package:general/src/features/profile/personal_data/domain/country_repository.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_my_country_uc.dart';

class _Repo extends Fake implements UserCountryRepository {
  _Repo(this.mine);

  final MyCountryModel mine;

  @override
  ResultFuture<BaseResponse<MyCountryModel>> fetchMyCountry(String? region) async =>
      Right(BaseResponse(success: true, message: '', data: mine));
}

/// The sign-up form asks for a country only when the server does not set it itself: in `auto` mode the form is silent
/// unless the IP named no country (`country_required`).
void main() {
  Future<bool> asks(WidgetTester tester, MyCountryModel mine) async {
    await di.reset();
    di.registerSingleton<FetchMyCountryUc>(FetchMyCountryUc(_Repo(mine)));
    final field = (userCountryFieldEntry.data['builder']! as PlaceWidgetBuilder);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Builder(builder: (c) => field(c, {'values': <String, String>{}, 'set': (String k, String? v) {}})),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final check = userCountryFieldEntry.data['check']! as String? Function(Map<String, String>);
    final blocked = check(<String, String>{}) != null;
    expect(find.byType(InkWell).evaluate().isNotEmpty, blocked, reason: 'the field shows exactly when it is required');
    return blocked;
  }

  testWidgets('user mode asks', (tester) async {
    expect(await asks(tester, const MyCountryModel(mode: 'user')), isTrue);
  });

  testWidgets('auto mode with a country from the IP does not ask', (tester) async {
    expect(await asks(tester, const MyCountryModel(mode: 'auto', editable: false)), isFalse);
  });

  testWidgets('auto mode with no country found asks (country_required)', (tester) async {
    expect(await asks(tester, const MyCountryModel(mode: 'auto', required: true)), isTrue);
  });
}
