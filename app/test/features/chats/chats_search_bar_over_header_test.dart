import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/chats_search_bar.dart';

void main() {
  testWidgets('the chats search field is built over the header', (tester) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(body: ChatsSearchBar(controller: TextEditingController(), onChanged: (_) {})),
      ),
    ));

    expect(tester.widget<AppSearchField>(find.byType(AppSearchField)).overHeader, isTrue);
  });
}
