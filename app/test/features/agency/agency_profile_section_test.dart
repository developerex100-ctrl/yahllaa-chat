import 'dart:io';
import 'package:hive/hive.dart';
import 'package:general/src/features/agency/domain/my_agency.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/agency/agency_module.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/widgets/agency_profile_section.dart';
import 'package:get_it/get_it.dart';

/// The agency card on a visitor's profile belongs to the agency feature; the theme only passes the user's agency in the subject.
void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('feat_hive').path));

  testWidgets('AgencyModule registers the agency section and it reads myAgency from the subject', (tester) async {
    AgencyModule().registerDependencies(GetIt.asNewInstance());

    final section = userProfileSections.all.firstWhere((s) => s.id == 'agency');
    expect(section.order, 10);

    const agency = MyHostsAgencyEntity(id: 7, name: 'A');
    const raw = {'id': 7, 'name': 'A', 'notice': '', 'image': '', 'member_count': 0};
    late Widget built;
    await tester.pumpWidget(Builder(builder: (context) {
      built = section.build(
        context,
        const UserProfileSubject(id: '1', data: {'agency': raw}),
      );
      return const SizedBox();
    }));

    expect(built, isA<AgencyProfileSection>());
    expect((built as AgencyProfileSection).agency, const MyHostsAgencyEntity(id: 7, name: 'A', notice: '', img: '', memberCount: 0));
  });
}
