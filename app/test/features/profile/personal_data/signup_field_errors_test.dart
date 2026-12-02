import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/personal_data/add_info_country_field.dart';
import 'package:general/src/features/profile/personal_data/data/model/my_country_model.dart';
import 'package:general/src/features/profile/personal_data/domain/country_repository.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_my_country_uc.dart';
import 'package:general/src/features/profile/personal_data/personal_data_places.dart';
import 'package:general/src/features/profile/presentation/common/profile_field_error.dart';

class _Repo extends Fake implements UserCountryRepository {
  @override
  ResultFuture<BaseResponse<MyCountryModel>> fetchMyCountry(
    String? region,
  ) async => const Right(
    BaseResponse(success: true, message: '', data: MyCountryModel()),
  );
}

/// A refused sign-up form shows what the server said about each field under that field (the server's text, already in the user's
/// language), not one general message. The form hands the refusals to the fields as `errors` (field name to messages).
///
/// Mutation: stop reading `args['errors']` in one of the fields and its case fails.
void main() {
  Future<void> pump(WidgetTester t, PlaceEntry entry, Object? errors) async {
    await di.reset();
    di.registerSingleton<FetchMyCountryUc>(FetchMyCountryUc(_Repo()));
    final field = entry.data['builder']! as PlaceWidgetBuilder;
    await t.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder:
            (_, __) => MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder:
                      (c) => field(c, {
                        'values': <String, String>{},
                        'set': (String k, String? v) {},
                        'errors': errors,
                      }),
                ),
              ),
            ),
      ),
    );
    await t.pump();
  }

  testWidgets('the birthday message sits under the birthday field', (t) async {
    await pump(t, birthdayFieldEntry, {
      'birthday': ['يجب أن يكون تاريخ الميلاد بصيغة سنة-شهر-يوم'],
    });
    expect(find.byKey(const ValueKey('field_error_birthday')), findsOneWidget);
    expect(
      find.text('يجب أن يكون تاريخ الميلاد بصيغة سنة-شهر-يوم'),
      findsOneWidget,
    );
  });

  testWidgets('the country message sits under the country field', (t) async {
    await pump(t, userCountryFieldEntry, {
      'country_id': ['The selected country id is invalid.'],
    });
    expect(
      find.byKey(const ValueKey('field_error_country_id')),
      findsOneWidget,
    );
    expect(find.text('The selected country id is invalid.'), findsOneWidget);
  });

  testWidgets(
    'a message about another field is not drawn here, and no errors draw nothing',
    (t) async {
      await pump(t, birthdayFieldEntry, {
        'country_id': ['x'],
      });
      expect(find.byKey(const ValueKey('field_error_birthday')), findsNothing);
      await pump(t, birthdayFieldEntry, null);
      expect(find.byKey(const ValueKey('field_error_birthday')), findsNothing);
    },
  );

  test('several messages of one field are all kept', () {
    expect(
      ProfileFieldError.of({
        'a': ['one', 'two'],
      }, 'a'),
      ['one', 'two'],
    );
    expect(ProfileFieldError.of({'a': 'one'}, 'a'), ['one']);
    expect(ProfileFieldError.of('nope', 'a'), isEmpty);
  });
}
