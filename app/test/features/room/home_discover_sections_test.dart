import 'dart:io';
import 'package:hive/hive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/games/games_module.dart';
import 'package:general/src/components/discover/discover_sections.dart';
import 'package:general/src/components/discover/home_discover_sections.dart';
import 'package:get_it/get_it.dart';

/// The Discover tab draws its feature blocks (the games grid) through
/// [homeDiscoverSections]: the home knows no games class.
void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('feat_hive').path));

  final calls = <String>[];

  HomeDiscoverSection section(String id, int order, {String? feature}) =>
      HomeDiscoverSection(
        id: id,
        order: order,
        feature: feature,
        builder: (context, style) =>
            Text('$id:${style.horizontalPadding}:${style.title(context, "t") is Text}'),
        load: () => calls.add('load $id'),
        refresh: () => calls.add('refresh $id'),
      );

  setUp(calls.clear);
  tearDown(() {
    AppFeatures.reset();
    homeDiscoverSections.clear();
  });

  testWidgets('the home draws the registered blocks in order with the skin style',
      (tester) async {
    homeDiscoverSections
      ..register(section('b', 20))
      ..register(section('a', 10));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CustomScrollView(
          slivers: DiscoverSections.slivers(HomeDiscoverStyle(
            horizontalPadding: 7,
            title: (context, text) => const Text('heading'),
          )),
        ),
      ),
    ));
    expect(find.text('a:7.0:true'), findsOneWidget);
    expect(find.text('b:7.0:true'), findsOneWidget);
    expect(tester.getTopLeft(find.text('a:7.0:true')).dy,
        lessThan(tester.getTopLeft(find.text('b:7.0:true')).dy));
  });

  test('load and refresh reach every visible block and skip a closed feature', () {
    homeDiscoverSections
      ..register(section('a', 10))
      ..register(section('off', 20, feature: 'switched_off'));
    AppFeatures.applyFromJson({'switched_off': {'enabled': false}});
    DiscoverSections.load();
    DiscoverSections.refresh();
    expect(calls, ['load a', 'refresh a']);
  });

  test('with no block registered the tab draws nothing and fetches nothing', () {
    DiscoverSections.load();
    DiscoverSections.refresh();
    expect(calls, isEmpty);
    expect(
        DiscoverSections.slivers(HomeDiscoverStyle(
            horizontalPadding: 1, title: (_, __) => const SizedBox())),
        isEmpty);
  });

  test('the games module no longer puts a block there: its door is the Me menu row (games 1.4.5)', () {
    GamesModule().registerDependencies(GetIt.asNewInstance());
    expect(homeDiscoverSections.visible().map((s) => s.id), isNot(contains('games')));
    expect(profileMenuEntries.visible().map((e) => e.id), contains('games'));
  });
}
