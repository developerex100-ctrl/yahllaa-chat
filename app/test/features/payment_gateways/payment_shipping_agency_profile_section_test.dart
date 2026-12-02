import 'package:general/src/features/agency/domain/my_agency.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/app_modules.dart';
import 'package:general/src/components/agency_kit/host_agency_visibility.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/payment_gateways/charge_agency_module.dart';
import 'package:get_it/get_it.dart';

/// The shipping agency block of a visitor's profile comes from the payment module registering a UserProfileSection;
/// it draws nothing without an agency or while the panel hides the agency doors.
void main() {
  tearDown(() async {
    userProfileSections.clear();
    HostAgencyVisibility.clear();
    await GetIt.instance.reset();
  });

  Widget built(UserProfileSubject subject) {
    final e = userProfileSections.visible().singleWhere((s) => s.id == 'shipping_agency');
    late Widget w;
    // the builder never reads the context when it returns the empty block
    w = e.build(_FakeContext(), subject);
    return w;
  }

  test('registering ChargeAgencyModule puts the shipping agency block in the profile sections', () {
    ChargeAgencyModule().registerDependencies(GetIt.instance);
    final e = userProfileSections.visible().singleWhere((s) => s.id == 'shipping_agency');
    expect(e.order, 20);
    expect(e.placement, UserProfilePlacement.section);
    expect(appModules.whereType<ChargeAgencyModule>(), hasLength(1));
  });

  test('no agency in the payload: nothing is drawn', () {
    ChargeAgencyModule().registerDependencies(GetIt.instance);
    HostAgencyVisibility.set(true);
    expect(built(const UserProfileSubject(id: '1')), isA<SizedBox>());
  });

  test('an agency but the agency doors hidden: nothing is drawn', () {
    ChargeAgencyModule().registerDependencies(GetIt.instance);
    HostAgencyVisibility.set(false);
    final w = built(const UserProfileSubject(id: '1', data: {'shipping_agency': {'id': 7, 'name': 'n'}}));
    expect(w, isA<SizedBox>());
  });

  test('an agency with the doors open: a block is drawn', () {
    ChargeAgencyModule().registerDependencies(GetIt.instance);
    HostAgencyVisibility.set(true);
    final w = built(const UserProfileSubject(id: '1', data: {'shipping_agency': {'id': 7, 'name': 'n'}}));
    expect(w, isNot(isA<SizedBox>()));
  });
}

class _FakeContext extends Fake implements BuildContext {}
