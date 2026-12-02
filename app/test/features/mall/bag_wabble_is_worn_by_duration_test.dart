import 'dart:convert';
// The wabble is worn like a frame, for a duration. Its bag card shows
// the days left, with no "xN" counter and no "Used up" state, and the
// Use / Un use button puts it on or takes it off with the wabble's own type
// code. (The use-count card of/#150 was only ever used by the wabble
// and is gone.)
import '../../support/translation_files.dart';
import 'package:general/src/features/mall/bag_types.dart';
import 'package:general/src/features/mall/mall_strings.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/data/model/my_bag_model.dart';
import 'package:general/src/features/mall/mall.dart';

class _Repo implements BaseBagRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class _BagRepo implements BaseBagRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class _RecordingUseUnUse extends UseUnUseBloc {
  _RecordingUseUnUse()
      : super(
          unUseBagItemUseCase: UnUseBagItemUseCase(repository: _Repo()),
          useBagItemUseCase: UseBagItemUseCase(repository: _Repo()),
        );

  final sent = <BaseUseUnUseEvent>[];

  @override
  void add(BaseUseUnUseEvent event) => sent.add(event);
}

MyBagEntity _wabble(int id, {bool worn = false, String expire = '30'}) =>
    MyBagModel.fromJson({
      'id': id,
      'name': 'w$id',
      'type': 'wapel',
      'expire': expire,
      'is_used': worn,
      'is_dress': worn ? 1 : 0,
      'using': 0,
      // what the new server sends for a duration wabble
      'use_num': null,
    });

Widget _app(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
    );

void main() {
  late _RecordingUseUnUse useBloc;

  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('wabble_bag').path);
  });

  setUp(() async {
    await di.reset();
    useBloc = _RecordingUseUnUse();
    di.registerSingleton<UseUnUseBloc>(useBloc);
    di.registerSingleton<MyBagBloc>(MyBagBloc(
        getBackPackUseCase:
            GetBackBagUseCase(repository: _BagRepo())));
  });

  tearDown(() => di.reset());

  test('a wabble pack with use_num null (or any number) loads, and has no counter', () {
    expect(_wabble(1).expire, '30');
    final withNumber = MyBagModel.fromJson({
      'id': 2, 'name': 'w', 'type': 'wapel', 'expire': '9', 'use_num': 0,
    });
    expect(withNumber.expire, '9');
  });

  testWidgets('a wabble bought for 30 days shows the duration, worn state free of counters',
      (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(_app(BagProductItem(
        data: _wabble(1),
        tabType: MallOrBagType.wabble,
      )));
    });
    await tester.pump();
    expect(find.textContaining('30'), findsOneWidget);
    expect(find.textContaining('×'), findsNothing);
    expect(find.text('Used up'), findsNothing);
  });

  testWidgets('Use puts the wabble on with its type code; Un use takes it off',
      (tester) async {
    for (final worn in [false, true]) {
      useBloc.sent.clear();
      final item = _wabble(7, worn: worn);
      await tester.runAsync(() async {
        await tester.pumpWidget(_app(BagTabBarView(
          bagList: [item],
          selectedItem: item,
          tabType: MallOrBagType.wabble,
        )));
      });
      await tester.pump();

      final label = worn ? MallStrings.unUse : MallStrings.use;
      expect(find.text(label), findsOneWidget, reason: 'worn=$worn');
      expect(find.text('No uses left'), findsNothing);

      await tester.tap(find.text(label));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('No uses left'), findsNothing,
          reason: 'no "out of uses" toast any more');
      // the confirm dialog opened; confirm it
      expect(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_AnimatedDialog'), findsOneWidget);
      await tester.tap(find.descendant(
          of: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_AnimatedDialog'), matching: find.byType(AppButton)).last);
      await tester.pump(const Duration(milliseconds: 400));

      expect(useBloc.sent, hasLength(1), reason: 'worn=$worn');
      final e = useBloc.sent.single;
      if (worn) {
        expect(e, isA<UnUseEvent>());
        expect((e as UnUseEvent).param.type, '12');
        expect(e.param.itemId, '7');
      } else {
        expect(e, isA<UseEvent>());
        expect((e as UseEvent).param.type, '12');
        expect(e.param.itemId, '7');
      }
    }
  });

  test('no use-count card, badge, toast or string is left in the app', () {
    final badge = File(
        'lib/src/features/mall/presentation/bag/view/widgets/use_count_badge.dart');
    expect(badge.existsSync(), isFalse);
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final s = f.readAsStringSync();
      expect(s, isNot(contains('UseCountCard')), reason: f.path);
      expect(s, isNot(contains('usedUpToast')), reason: f.path);
    }
    for (final l in AppLanguage.builtIn.map((l) => l.code).where((c) => c != 'en')) {
      final s = jsonEncode(translationsOf(l));
      expect(s, isNot(contains('"No uses left"')), reason: l);
      expect(s, isNot(contains('"Used up"')), reason: l);
    }
  });
}
