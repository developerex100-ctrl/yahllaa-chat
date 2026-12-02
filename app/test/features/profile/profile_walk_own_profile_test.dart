import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show MyDataModel;

import 'profile_walk_harness.dart';

/// The signed-in user's own profile page (the one the "me" tab opens) follows the signed-in user's data, so what the editor
/// just saved is on it when the editor closes.
void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  testWidgets('after an edit the own profile shows the new name and bio', (tester) async {
    final bloc = await pumpWalk(tester, visitorOf(myFull, mine: true), me: myFull);
    expect(find.text('Sara'), findsOneWidget);
    expect(find.text('Hello there'), findsOneWidget);

    bloc.setMe(MyDataModel.fromJson({...myFull, 'name': 'Sara K', 'bio': 'Changed bio'}));
    await tester.pump(); // the state reaches the builder
    await tester.pump(); // and the builder draws it
    expect(find.text('Sara K'), findsOneWidget);
    expect(find.text('Changed bio'), findsOneWidget);
    expect(find.text('Sara'), findsNothing);
    expect(find.text('Hello there'), findsNothing);
  });
}
