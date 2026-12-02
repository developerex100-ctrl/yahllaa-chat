// A feature adds a tab to the bag through the place `mall.bag_section`; the bag knows no feature. Here the feature is a made-up one.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/bag_sections.dart';
import 'package:general/src/features/mall/mall.dart';

void main() {
  late Directory tmp;
  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_bag_sections');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });
  tearDownAll(() async => Hive.close());
  tearDown(() async {
    Places.clearPlace(bagSectionPlace);
    await di.reset();
  });

  test('the specs come in the order the features gave, with their title keys', () {
    Places.register(bagSectionPlace, const PlaceEntry(id: 'qa_b', order: 20, data: {'title': 'Second'}));
    Places.register(bagSectionPlace, const PlaceEntry(id: 'qa_a', order: 10, data: {'title': 'First'}));

    final specs = bagSectionSpecs();

    expect(specs.map((s) => s.slug), ['qa_a', 'qa_b']);
    expect(specs.map((s) => s.title), ['First', 'Second']);
  });

  test('no feature fills the place: the bag has no extra tab', () {
    expect(bagSectionSpecs(), isEmpty);
  });

  testWidgets('a section with onTap makes its rows tappable and a section without stays plain', (t) async {
    final tapped = <int>[];
    Places.register(bagSectionPlace, PlaceEntry(id: 'qa_a', order: 10, data: {'title': 'Qa Section', 'onTap': (BuildContext c, BagSectionItem i) => tapped.add(i.id)}));
    Places.register(bagSectionPlace, const PlaceEntry(id: 'qa_b', order: 20, data: {'title': 'Qa Plain'}));
    final repo = _Repo();
    di.registerLazySingleton(() => MyBagBloc(getBackPackUseCase: GetBackBagUseCase(repository: repo)));
    di.registerLazySingleton<UseUnUseBloc>(() => UseUnUseBloc(unUseBagItemUseCase: UnUseBagItemUseCase(repository: repo), useBagItemUseCase: UseBagItemUseCase(repository: repo)));
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);

    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: BagPage(sectionLoader: () async => {
              'qa_a': [const BagSectionItem(id: 7, name: 'Qa item', image: '')],
              'qa_b': [const BagSectionItem(id: 8, name: 'Plain item', image: '')],
            }),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await t.ensureVisible(find.text('Qa Section'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Qa Section'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
    await t.tap(find.text('Qa item'));
    await t.pump();
    expect(tapped, [7]);

    await t.ensureVisible(find.text('Qa Plain'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Qa Plain'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
    await t.tap(find.text('Plain item'));
    await t.pump();
    expect(tapped, [7], reason: 'a section without onTap does nothing on a tap');
    expect(t.takeException(), isNull);
  });

  testWidgets('the bag shows the tab of a feature and its items when the tab is tapped', (t) async {
    Places.register(bagSectionPlace, const PlaceEntry(id: 'qa_a', order: 10, data: {'title': 'Qa Section'}));
    final repo = _Repo();
    di.registerLazySingleton(() => MyBagBloc(getBackPackUseCase: GetBackBagUseCase(repository: repo)));
    di.registerLazySingleton<UseUnUseBloc>(() => UseUnUseBloc(unUseBagItemUseCase: UnUseBagItemUseCase(repository: repo), useBagItemUseCase: UseBagItemUseCase(repository: repo)));
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);

    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: BagPage(sectionLoader: () async => {'qa_a': [BagSectionItem.fromJson({'id': 7, 'name': 'Qa item', 'image': '', 'qa_field': 'kept'})]}),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));

    expect(find.text('Qa Section'), findsOneWidget);
    await t.ensureVisible(find.text('Qa Section'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Qa Section'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }

    expect(find.text('Qa item'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  Future<void> openSection(WidgetTester t) async {
    final repo = _Repo();
    di.registerLazySingleton(() => MyBagBloc(getBackPackUseCase: GetBackBagUseCase(repository: repo)));
    di.registerLazySingleton<UseUnUseBloc>(() => UseUnUseBloc(unUseBagItemUseCase: UnUseBagItemUseCase(repository: repo), useBagItemUseCase: UseBagItemUseCase(repository: repo)));
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(home: BagPage(sectionLoader: () async => {'qa_a': [BagSectionItem.fromJson({'id': 7, 'name': 'Qa item', 'image': '', 'qa_field': 'kept'})]})),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    await t.ensureVisible(find.text('Qa Section'));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Qa Section'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
  }

  testWidgets('a feature that fills bag.section_row draws its section rows, with the item as args', (t) async {
    Map<String, Object?>? got;
    Places.register(bagSectionPlace, const PlaceEntry(id: 'qa_a', order: 10, data: {'title': 'Qa Section'}));
    Places.register(
      bagSectionRowPlace,
      PlaceEntry(id: 'qa_a', data: {
        'row': (BuildContext c, Map<String, Object?> args) {
          got = args;
          return Text('drawn ${args['name']}');
        },
      }),
    );
    addTearDown(() => Places.clearPlace(bagSectionRowPlace));
    await openSection(t);
    expect(find.text('drawn Qa item'), findsOneWidget);
    expect(got!['slug'], 'qa_a');
    expect(got!['id'], 7);
    expect((got!['item'] as Map)['qa_field'], 'kept', reason: 'the whole item json reaches the feature');
    expect(find.byType(AppListRow), findsNothing);
  });

  testWidgets('a section nobody drew keeps the plain list row', (t) async {
    Places.register(bagSectionPlace, const PlaceEntry(id: 'qa_a', order: 10, data: {'title': 'Qa Section'}));
    await openSection(t);
    expect(find.byType(AppListRow), findsOneWidget);
  });
}

class _Repo implements BaseBagRepository {
  @override
  ResultFuture<BaseResponse<List<MyBagModel>>> fetchMyBag({required String type}) async =>
      Right(BaseResponse<List<MyBagModel>>(success: true, message: '', data: const []));

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(invocation.memberName.toString());
}
