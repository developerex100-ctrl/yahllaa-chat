// With the profile a user's number is drawn as "UID: n" (English in every language) and the account id is drawn nowhere next
// to it; without the add-on the same widget draws "ID: n".
import 'package:general/src/core/base/public_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show MyDataModel;
import 'package:general/src/core/widgets/public_id/public_id_view.dart';
import 'package:general/src/features/profile/uid/uid_places.dart';

void main() {
  tearDown(Places.clear);

  Future<void> draw(WidgetTester tester, Map<String, Object?> json) async {
    final user = MyDataModel.fromJson(json);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: PublicIdView(value: user.shownId, extras: user.extras))),
    ));
    await tester.pump();
  }

  testWidgets('with the profile UID entry: UID line only, the account id is not shown', (tester) async {
    Places.register(publicIdPlace, userUidEntry);
    await draw(tester, {'id': 1, 'name': 'Sara', 'uid': '9000123'});
    expect(find.text('UID: 9000123'), findsOneWidget);
    expect(find.textContaining('ID: 1'), findsNothing);
    expect(find.textContaining(RegExp(r'(^|\s)ID: ')), findsNothing);
  });

  testWidgets('without the entry (base only): the account id is the ID line', (tester) async {
    await draw(tester, {'id': 1, 'name': 'Sara', 'uid': '9000123'});
    expect(find.text('ID: 1'), findsOneWidget);
    expect(find.textContaining('UID'), findsNothing);
  });
}
