// A last-message preview in English inside the Arabic screen sits at the start of the screen (the right), not at the left of its own text direction.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/message_icon_type.dart';

void main() {
  testWidgets('an English preview in a right-to-left screen starts at the right edge', (tester) async {
    tester.view.physicalSize = const Size(375, 200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: Row(children: [Expanded(child: MessageIconType(type: 'text', message: 'See you tomorrow'))])),
        ),
      ),
    ));

    final box = tester.getRect(find.text('See you tomorrow'));
    expect(375 - box.right, lessThan(box.left), reason: 'the text hugs the right edge');
  });
}
