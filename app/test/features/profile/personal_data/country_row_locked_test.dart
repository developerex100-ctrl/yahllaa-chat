import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/features/profile/personal_data/country_places.dart';
import 'package:general/src/features/profile/personal_data/country_routes.dart';
import 'package:general/src/features/profile/personal_data/country_strings.dart';

/// The country row of the edit screen opens the country screen, unless the server set the country itself
/// (`country_locked`): then it shows the country and never changes it.
void main() {
  tearDown(() => const MyDataModel().clearInstance());

  Future<List<String?>> tapRow(WidgetTester tester, Map<String, Object?> me) async {
    MyDataModel.fromJson(me);
    final pushed = <String?>[];
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
      onGenerateRoute: (s) {
        pushed.add(s.name);
        return MaterialPageRoute<bool>(settings: s, builder: (_) => const Text('country screen'));
      },
      home: Builder(
        builder: (context) => countryEditRow(
          context,
          ({required title, required subtitle, required isFlagIcon, required onTap}) =>
              TextButton(onPressed: onTap, child: Text(title)),
        ),
      ),
    )));
    pushed.clear();
    await tester.tap(find.text('EG'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    return pushed;
  }

  testWidgets('a free country opens the country screen', (tester) async {
    final pushed = await tapRow(tester, {
      'id': 1,
      'country': {'id': 1, 'iso': 'EG'},
    });
    expect(pushed, [UserCountryRoutes.countriesScreen]);
  });

  testWidgets('a country the server locked opens nothing', (tester) async {
    final pushed = await tapRow(tester, {
      'id': 1,
      'country_locked': true,
      'country': {'id': 1, 'iso': 'EG'},
    });
    expect(pushed, isEmpty);
    expect(find.text(UserCountryStrings.notEditable.tr()), findsOneWidget, reason: 'the user is told why');
  });
}
