import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/personal_data/personal_data_places.dart';

/// The birthday line of the sign-up form takes the theme's accent when it is focused. It was a fixed green, a hue that means "done",
/// on a line that only says "you are here". An error keeps the red, which does mean something.
///
/// Mutation: put `AppRole.success` back in the focused border of `_BirthdayField` and the first case fails; put `AppRole.accent` in
/// the error border and the second fails.
void main() {
  Future<InputDecoration> pumpField(WidgetTester t) async {
    await di.reset();
    final field = birthdayFieldEntry.data['builder']! as PlaceWidgetBuilder;
    await t.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (c) => field(c, {'values': <String, String>{}, 'set': (String k, String? v) {}, 'errors': null}),
            ),
          ),
        ),
      ),
    );
    await t.pump();
    return t.widget<TextField>(find.byType(TextField)).decoration!;
  }

  Color lineOf(InputBorder? border) => (border! as UnderlineInputBorder).borderSide.color;

  testWidgets('the focused line is the accent of the theme, not the green of "done"', (t) async {
    final decoration = await pumpField(t);

    expect(AppRole.accent, isNot(AppRole.success), reason: 'the two must differ, or this case cannot tell them apart');
    expect(lineOf(decoration.focusedBorder), AppRole.actionInk);
  });

  testWidgets('the error line is still the red of an error', (t) async {
    final decoration = await pumpField(t);

    expect(AppRole.danger, isNot(AppRole.accent));
    expect(lineOf(decoration.errorBorder), AppRole.danger);
  });
}
