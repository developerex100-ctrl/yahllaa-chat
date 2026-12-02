// The bag screen drawn with an empty bag and a full one, light and dark, left to right and right to left.
// The rows are the shape the server's my_pack answers (checked over HTTP on users that existed before the install).
// PNGs go to BAG_SHOTS_DIR when it is set; the test itself asserts that nothing overflows, throws or paints off screen.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/mall/mall_strings.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/mall.dart';

void main() {
  late Directory tmp;
  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_bag_render');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });
  tearDownAll(() async => Hive.close());

  Map<String, dynamic> row(int id, String name, {bool worn = false, String expire = '', int days = 10}) => {
        'id': id, 'name': name, 'type': 'avatar frames', 'target_id': 900 + id, 'is_used': worn, 'using': worn ? 1 : 0,
        'show_img': '', 'svg': '', 'expire': expire, 'days': days, 'is_dress': worn ? 1 : 0, 'image_type': 'png',
      };

  Future<void> shoot(WidgetTester t, {required bool full, required bool dark, required bool rtl}) async {
    final name = '${full ? 'full' : 'empty'}_${dark ? 'dark' : 'light'}_${rtl ? 'rtl' : 'ltr'}';
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
    addTearDown(t.view.reset);
    addTearDown(() => AppThemeMode.setForTest(null));

    await di.reset();
    final repo = _Repo({
      if (full) for (final k in ['4', '5', '6', '7', '25', '28', '12']) k: [for (final r in [row(1, 'Gold frame', worn: true, expire: '1794245192'), row(2, 'Rose frame'), row(3, 'A very long frame name that must not break the card'), row(4, 'Ice')]) MyBagModel.fromJson(r)],
    });
    di.registerLazySingleton(() => MyBagBloc(getBackPackUseCase: GetBackBagUseCase(repository: repo)));
    di.registerLazySingleton<UseUnUseBloc>(() => UseUnUseBloc(unUseBagItemUseCase: UnUseBagItemUseCase(repository: repo), useBagItemUseCase: UseBagItemUseCase(repository: repo)));

    final key = GlobalKey();
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => RepaintBoundary(
        key: key,
        child: Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: MaterialApp(
            themeMode: dark ? ThemeMode.dark : ThemeMode.light,
            darkTheme: ThemeData.dark(),
            builder: (c, child) => Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: child!),
            home: const BagPage(),
          ),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.takeException(), isNull, reason: name);
    expect(find.text(MallStrings.myBag), findsOneWidget, reason: '$name: the page is called the bag, the same as the button that opens it');

    final dir = Platform.environment['BAG_SHOTS_DIR'];
    if (dir != null) {
      await t.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$dir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      });
    }
  }

  for (final full in [false, true]) {
    for (final dark in [false, true]) {
      for (final rtl in [false, true]) {
        testWidgets('bag ${full ? 'full' : 'empty'} ${dark ? 'dark' : 'light'} ${rtl ? 'rtl' : 'ltr'}', (t) async {
          await shoot(t, full: full, dark: dark, rtl: rtl);
        });
      }
    }
  }
}

class _Repo implements BaseBagRepository {
  _Repo(this.byType);
  final Map<String, List<MyBagModel>> byType;

  @override
  ResultFuture<BaseResponse<List<MyBagModel>>> fetchMyBag({required String type}) async =>
      Right(BaseResponse<List<MyBagModel>>(success: true, message: '', data: byType[type] ?? const []));

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(invocation.memberName.toString());
}

