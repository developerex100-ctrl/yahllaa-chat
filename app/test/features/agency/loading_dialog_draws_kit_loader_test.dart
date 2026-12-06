import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/ui/app_loading.dart';
import 'package:general/src/features/agency/presentation/search_agency_screen/bloc/agency_search/loading_dialog_widget.dart';

/// The agency search loading dialog shows the kit's loader (`AppLoading`) and no loader of its own, whatever theme is on.
void main() {
  testWidgets('the loading dialog draws the kit AppLoading', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Builder(builder: (c) {
          ctx = c;
          return const SizedBox();
        }),
      ),
    ));
    showCustomLoadingDialog(ctx);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AppLoading), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
