// Each card of the follow row reads its own badge by an explicit key, never by comparing the translated title.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/model/user_model.dart';
import 'package:general/src/features/profile/presentation/profile/view/components/counter_widget.dart';
import 'package:general/src/features/profile/presentation/profile/view/widgets/f_f_f_body.dart';

import 'profile_walk_harness.dart';

void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  testWidgets('the followers, friends and visitors cards show their own unread count, and the card of the people I follow shows none', (tester) async {
    final me = {
      ...myFull,
      'unread_counter': {'followeds': 11, 'followers': 22, 'friend': 33, 'visitor': 44},
    };
    await pumpWalk(tester, Scaffold(body: FFLFBody(data: UserModel.fromJson(myFull), isMyProfile: true)), me: me);
    final counts = tester.widgetList<CounterWidget>(find.byType(CounterWidget)).map((w) => w.count).toList();
    // the server's `followeds` is the follows that point at me (the new followers): the followers card; what I follow has nothing new
    expect(counts, ['0', '11', '33', '44']);
  });
}
