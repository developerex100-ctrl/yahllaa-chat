import 'dart:io';
import 'package:hive/hive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/agency/agency_module.dart';
import 'package:get_it/get_it.dart';

/// The shipping-agency charge screen draws its target picker through the `charge.target` place;
/// without the agency feature filling it the screen stays empty.
void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('feat_hive').path));

  tearDown(Places.clear);

  test('AgencyModule fills the charge.target place with a builder and a pickedId', () {
    Places.clear();
    expect(Places.entries('charge.target'), isEmpty);

    AgencyModule().registerDependencies(GetIt.asNewInstance());

    final e = Places.entry('charge.target', 'agency')!;
    expect(e.get<Function>('builder'), isNotNull);
    expect(e.get<Function>('pickedId'), isNotNull);
  });

  test('a build without the agency feature picks nobody', () {
    Places.clear();

    expect(Places.entry('charge.target', 'agency'), isNull);
  });
}
