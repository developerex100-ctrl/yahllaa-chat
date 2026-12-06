import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/agency/domain/my_agency.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/widgets/agency_profile_section.dart';
import 'package:general/src/features/agency/presentation/search_agency_screen/view/search_for_agency_screen.dart';

/// Owner 11-16: an agency's picture is a rounded square (the corner a fixed share of the side), a person's is a circle. What is drawn is
/// measured, not only the shape the widget was asked for: the clip's corner against the picture's side.
bool _rtl = false;

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        builder: (c, w) => Directionality(textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr, child: w!),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );

/// the corner of the picture's clip (the first ClipRRect under [under])
double _corner(WidgetTester t, Finder under) {
  final clip = t.widget<ClipRRect>(find.descendant(of: under, matching: find.byType(ClipRRect)).first);
  return (clip.borderRadius as BorderRadius).topLeft.x;
}

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('agency_pictures').path));

  for (final w in [360.0, 411.0]) {
    for (final rtl in [false, true]) {
      testWidgets('agency search: the agency is a square of the shared corner ratio and wears no frame (w=$w rtl=$rtl)', (t) async {
        _rtl = rtl;
        t.view.physicalSize = Size(w * 3, 900 * 3);
        t.view.devicePixelRatio = 3;
        addTearDown(t.view.reset);
        await t.pumpWidget(_host(SearchItemWidget(
          id: '1',
          ownerId: '2',
          name: 'Agency',
          bio: 'b',
          image: '',
          ownerImage: '',
          usersNumber: '3',
          onTap: () {},
        )));
        await t.pump();

        final picture = find.byType(UserImage);
        expect(picture, findsOneWidget);
        final side = t.widget<UserImage>(picture).imageSize!;
        expect(_corner(t, picture), closeTo(side * AppRadius.entityRatio, 0.01), reason: 'a square of the shared ratio, not a circle');
        expect(_corner(t, picture), lessThan(side / 2));

        final box = t.getRect(find.descendant(of: picture, matching: find.byType(Container)).first);
        expect(box.width, closeTo(55.w, 0.5));
        expect(box.height, closeTo(55.w, 0.5), reason: 'square');

        // owner 11-22: a frame is a person's; the owner's VIP frame on the agency's picture is "not logical at all"
        expect(t.widget<UserImage>(picture).overlay, isNull, reason: 'the agency wears no frame');
        expect(t.getRect(picture).width, closeTo(55.w, 0.5), reason: 'nothing drawn wider than the picture itself');
        t.takeException();
      });
    }
  }

  testWidgets('the agency card on a profile: the agency is a square of 55 of the shared ratio', (t) async {
    await t.pumpWidget(_host(const AgencyProfileSection(agency: MyHostsAgencyEntity(id: 7, name: 'A', img: '', memberCount: 3))));
    await t.pump();
    final picture = find.byType(EntityImage);
    expect(picture, findsOneWidget);
    final box = t.getRect(find.descendant(of: picture, matching: find.byType(Container)).first);
    expect(box.width, closeTo(55.w, 0.5));
    expect(box.height, closeTo(55.w, 0.5), reason: 'square');
    expect(_corner(t, picture), closeTo(55.w * AppRadius.entityRatio, 0.01));
    t.takeException();
  });
}
