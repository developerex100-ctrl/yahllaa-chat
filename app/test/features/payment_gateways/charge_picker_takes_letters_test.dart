// Ashraf's complaint (owner 2026-11-27, tracker 94): the user field of the charge screen opened a numbers keyboard and dropped every letter, so a special id with
// letters could not be typed even when the server finds it. An id field takes letters and digits, is sent exactly as typed, and is left alone by the keyboard's
// correction; the amount stays digits.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/payment_gateways/presentation/charge_agency/charge_target_picker.dart';

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))),
    );

void main() {
  final searched = <String>[];
  late TextEditingController id;
  late TextEditingController amount;

  setUp(() {
    searched.clear();
    id = TextEditingController();
    amount = TextEditingController();
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(ChargeTargetPicker(
      userType: ValueNotifier<int>(1),
      searchController: id,
      amountController: amount,
      onTransfer: () {},
      search: (type, typed) async {
        searched.add('$type:$typed');
        return [const ChargePick(id: '7', name: 'Ahmed', shown: 'AB12cd', image: '')];
      },
    )));
    await tester.pump();
  }

  EditableText field(WidgetTester tester) => tester.widget<EditableText>(find.descendant(of: find.byType(ChargeTargetPicker), matching: find.byType(EditableText)).first);

  testWidgets('the user id field is a text field: letters keyboard, no correction, no suggestions, no digits-only filter', (tester) async {
    await open(tester);
    final f = field(tester);

    expect(f.keyboardType, TextInputType.visiblePassword);
    expect(f.autocorrect, isFalse);
    expect(f.enableSuggestions, isFalse);
    var value = const TextEditingValue();
    for (final x in f.inputFormatters ?? const <TextInputFormatter>[]) {
      value = x.formatEditUpdate(value, const TextEditingValue(text: 'AB12cd'));
    }
    expect(value.text, 'AB12cd', reason: 'no formatter drops a letter');
  });

  testWidgets('a letter is kept in the field and is searched exactly as typed', (tester) async {
    await open(tester);

    await tester.enterText(find.descendant(of: find.byType(ChargeTargetPicker), matching: find.byType(EditableText)).first, 'AB12cd');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(id.text, 'AB12cd');
    expect(searched, ['user:AB12cd']);
  });

  testWidgets('the amount field of a picked person stays digits only', (tester) async {
    await open(tester);
    await tester.enterText(find.descendant(of: find.byType(ChargeTargetPicker), matching: find.byType(EditableText)).first, 'AB12cd');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    await tester.tap(find.text('Ahmed'));
    await tester.pump();

    final fields = tester.widgetList<EditableText>(find.descendant(of: find.byType(ChargeTargetPicker), matching: find.byType(EditableText))).toList();
    expect(fields, hasLength(2), reason: 'the id field and the amount field');
    expect(fields.last.keyboardType, TextInputType.number);
    await tester.enterText(find.descendant(of: find.byType(ChargeTargetPicker), matching: find.byType(EditableText)).last, '12ab5');
    expect(amount.text, '125');
  });
}
