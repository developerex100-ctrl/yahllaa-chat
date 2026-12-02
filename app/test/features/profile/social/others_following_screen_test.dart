import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/model/user_model.dart';
import 'package:general/src/features/profile/social/presentation/f_f_f_v/view/page/others_following_screen.dart';


/// The one list of another person a visitor opens: the people he follows, one page after another, asked for his id.
void main() {

  UserModel person(int id, String name) => UserModel.fromJson({'id': id, 'name': name, 'profile': const {'image': ''}});

  testWidgets('it asks for the person by his id, lists the people of the first page', (tester) async {
    final asked = <String>[];
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: OthersFollowingScreen(
            userId: '42',
            load: (userId, page) async {
              asked.add('$userId/$page');
              return (people: [person(page * 10 + 1, 'Layla $page')], lastPage: 2);
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(asked, ['42/1']);
    expect(find.text('Layla 1'), findsOneWidget);
  });

  testWidgets('a refused or failed read shows the message, not a list', (tester) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: OthersFollowingScreen(userId: '42', load: (_, __) async => throw StateError('403')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byType(ListView), findsNothing);
  });
}
