import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/messages/presentation/messages/view/widgets/opens_full_profile.dart';

void main() {
  setUp(Places.clear);
  tearDown(Places.clear);

  testWidgets('a tap on the header title block opens the full profile of the peer', (tester) async {
    final opened = <Object?>[];
    Places.register(
      'user.open',
      PlaceEntry(id: 'profile', data: {
        'call': (Map<String, Object?> args) async {
          opened.add(args['userId']);
          return <String, Object?>{};
        },
      }),
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        appBar: AppBar(
          title: Builder(
            builder: (context) => InkWell(
              key: const ValueKey('title_block'),
              onTap: () => openFullProfile(context, '42'),
              child: const Text('Lina'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.byKey(const ValueKey('title_block')));
    await tester.pump();
    expect(opened, ['42']);
  });
}
