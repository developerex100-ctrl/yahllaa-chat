import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/agency/presentation/search_agency_screen/view/search_for_agency_screen.dart';

/// The chat button on an agency row opens a DM with the agency owner; the chats feature reads the exemption (strangerCapExempt) from the
void main() {
  tearDown(Places.clear);

  testWidgets('the owner chat button sends the key the chats feature reads', (tester) async {
    Map<String, Object?>? opened;
    Places.register(
      'chats.open',
      PlaceEntry(id: 'chats', data: {
        'openConversation': (BuildContext _, Map<String, Object?> args) async => opened = args,
      }),
    );

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: SearchItemWidget(
            id: '1', name: 'A', image: '', ownerImage: '', ownerId: '77',
            usersNumber: '0', onTap: () {}, bio: '', ownerName: 'Owner',
          ),
        ),
      ),
    ));

    await tester.tap(find.byIcon(Icons.chat_bubble_outline));
    await tester.pump();

    final extras = Map<String, Object?>.from(opened!['extras']! as Map);
    expect(extras['stranger_cap_exempt'], isTrue);
    expect(extras.containsKey('agency_owner'), isFalse);
  });
}
