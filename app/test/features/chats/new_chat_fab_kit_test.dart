import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/ui/app_fab.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/new_chat_fab.dart';

void main() {
  testWidgets('the new-chat button is the kit button, with no raw floating button of its own and no frame on its shape', (tester) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => const MaterialApp(home: Scaffold(floatingActionButton: NewChatFab())),
      ),
    );
    expect(find.byType(AppFab), findsOneWidget);
    final raw = tester.widget<FloatingActionButton>(find.byType(FloatingActionButton));
    expect(raw.shape, isNull);
    expect(raw.heroTag, isNull);
    final shape =
        tester.widget<Material>(find.descendant(of: find.byType(FloatingActionButton), matching: find.byType(Material)).first).shape;
    expect(shape is OutlinedBorder ? (shape as OutlinedBorder).side : BorderSide.none, BorderSide.none);
  });
}
