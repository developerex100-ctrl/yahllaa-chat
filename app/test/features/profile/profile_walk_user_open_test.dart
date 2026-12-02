import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/profile/profile_places.dart';
import 'package:general/src/features/profile/profile_routes.dart';
import 'package:general/src/features/profile/user_profile_parameter.dart';

import 'profile_walk_harness.dart';

/// `user.open` with no one named opens the viewer's own profile with the viewer's data (it opened an empty page).
void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  testWidgets('user.open with no id and no user opens the viewer\'s own data, not an empty page', (tester) async {
    await pumpWalk(tester, const Scaffold(body: SizedBox()), me: myFull);
    final context = tester.element(find.byType(Scaffold));
    // it answers when the page it opens closes
    unawaited(userOpenEntry.get<Future<Map<String, Object?>> Function(Map<String, Object?>)>('call')!({'context': context}));
    await tester.pump();
    expect(pushed, [ProfileRoutes.userProfile]);
    final param = pushedArgs.single! as UserProfileParameter;
    expect(param.userId, isNull);
    expect(param.userData?.id, 3);
    expect(param.userData?.name, 'Sara');
  });
}
