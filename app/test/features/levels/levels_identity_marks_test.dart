// The three level pictures of the identity row, put in by the levels feature after the VIP mark: wealth (sender), charm (receiver), charge, each in a
// box of the shape the server measured for its picture (the plate shape when it says nothing), never stretched, in that order; a ladder with no
// picture has no box, and a picture that cannot be loaded takes its box with it. The one batched read (`levels` data source) wins over the `level`
// object of the user's own answer. The white «Lv.N» chip is gone.
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/user_fields.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/levels/data/levels_repository.dart';
import 'package:general/src/features/levels/levels_end_points.dart';
import 'package:general/src/features/levels/levels_module.dart';
import 'package:general/src/features/levels/levels_reading.dart';
import 'package:get_it/get_it.dart';

const _all = UserExtras({
  'level': {'sender_level': 6, 'sender_img': 'files/levels/sender/lv-006.png', 'receiver_level': 3, 'receiver_img': 'files/levels/receiver/lv-003.png'},
});
const _noLevels = IdentitySubject(publicId: '222', flagIso: 'EG', age: 24, gender: 1);
const _withLevels = IdentitySubject(publicId: '222', flagIso: 'EG', age: 24, gender: 1, extras: _all);

IdentitySubject _loaded(Map<String, Object?> data) => _noLevels.withLoaded({'levels': data});

/// The three pictures as the server answers them, each with its own measured shape.
final IdentitySubject _measured = _loaded({
  'sender_img': 's.png',
  'sender_aspect': 3.0,
  'receiver_img': 'r.png',
  'receiver_aspect': 2.0,
  'charge_img': 'c.png',
  'charge_aspect': 1.5,
});

Widget _app(Widget child, {TextDirection dir = TextDirection.ltr}) => ScreenUtilInit(
      designSize: const Size(900, 812),
      builder: (_, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, c) => Directionality(textDirection: dir, child: c!),
        home: Scaffold(body: Align(alignment: Alignment.topLeft, child: child)),
      ),
    );

/// The pictures in the order a reader meets them: line by line, left to right (right to left in Arabic).
List<String> _readingOrder(WidgetTester tester, {required bool rtl}) {
  final plates = tester.widgetList<LevelPlate>(find.byType(LevelPlate)).toList();
  final at = {
    for (final p in plates)
      p.picture.url: (tester.getTopLeft(find.byWidget(p)).dy, rtl ? -tester.getTopRight(find.byWidget(p)).dx : tester.getTopLeft(find.byWidget(p)).dx),
  };
  final urls = at.keys.toList()..sort((a, b) => at[a]!.$1 != at[b]!.$1 ? at[a]!.$1.compareTo(at[b]!.$1) : at[a]!.$2.compareTo(at[b]!.$2));
  return urls;
}

class _Dio extends Fake implements DioFactory {
  final calls = <(String, Map<String, dynamic>?)>[];

  @override
  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    bool forceRefresh = false,
    Duration? cacheDuration,
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  }) async {
    calls.add((path, queryParameters));
    return Response<dynamic>(
      requestOptions: RequestOptions(path: path),
      data: {
        'success': true,
        'data': {
          '12': {'sender_img': 'a.png', 'sender_aspect': 3.1, 'receiver_img': '', 'receiver_aspect': 3.1, 'charge_img': 'c.png', 'charge_aspect': 2.0},
        },
      },
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final tmp = await Directory.systemTemp.createTemp('levels_identity_marks');
    Hive.init('${tmp.path}/hive');
    EndPoints.androidPath = tmp.path;
    EndPoints.iosPath = tmp.path;
    EndPoints.setStorageBaseUrl('https://cdn.example/files/');
  });

  setUp(() {
    Places.register(
      'user.flag',
      PlaceEntry(id: 'test_flag', data: {
        'builder': (BuildContext c, Map<String, Object?> a) => Container(width: a['width'] as double, height: a['height'] as double, color: const Color(0xFFCE1126)),
      }),
    );
    identityMarks.register(levelMarksEntry);
  });
  tearDown(() {
    Places.clear();
    identityMarks.clear();
    identityDataSources.clear();
    IdentityDirectory.instance.reset();
  });

  Future<void> draw(WidgetTester tester, Widget row, {TextDirection dir = TextDirection.ltr}) async {
    tester.view.physicalSize = const Size(900, 120);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(row, dir: dir));
    await tester.pump(const Duration(milliseconds: 100));
  }

  List<Size> boxes(WidgetTester tester) => [for (final b in tester.widgetList(find.byType(IdentityMarkBox))) tester.getSize(find.byWidget(b))];

  testWidgets('the pictures are in the order wealth, charm, charge, each box has its own picture', (tester) async {
    await draw(tester, IdentityRow(subject: _measured, showId: false));
    expect(_readingOrder(tester, rtl: false), ['s.png', 'r.png', 'c.png']);
    expect(find.textContaining('Lv.'), findsNothing, reason: 'the white chip is gone');
  });

  testWidgets('right to left: the same order, mirrored', (tester) async {
    await draw(tester, IdentityRow(subject: _measured, showId: false), dir: TextDirection.rtl);
    expect(_readingOrder(tester, rtl: true), ['s.png', 'r.png', 'c.png']);
  });

  testWidgets('every box has the shape the server measured for its picture: 22 high, 66 / 44 / 33 wide', (tester) async {
    await draw(tester, IdentityRow(subject: _measured, showId: false));
    expect(boxes(tester), const [Size(66, 22), Size(44, 22), Size(33, 22)]);
  });

  testWidgets('dense rows hand 18 high: 54 / 36 / 27 wide', (tester) async {
    await draw(tester, IdentityRow(subject: _measured, showId: false, dense: true));
    expect(boxes(tester), const [Size(54, 18), Size(36, 18), Size(27, 18)]);
  });

  testWidgets('a picture the server gave no shape for takes the plate shape 228 x 73', (tester) async {
    await draw(tester, IdentityRow(subject: _loaded({'sender_img': 's.png'}), showId: false));
    final size = boxes(tester).single;
    expect(size.height, 22);
    expect(size.width, closeTo(68.7123, 0.001));
    expect(levelPictureAspect, closeTo(3.1233, 0.0001));
  });

  testWidgets('the picture is fitted inside its box, never filled or stretched', (tester) async {
    await draw(tester, IdentityRow(subject: _measured, showId: false));
    final images = tester.widgetList<ImageViewWidget>(find.byType(ImageViewWidget)).toList();
    expect(images, hasLength(3));
    for (final image in images) {
      expect(image.boxFit, BoxFit.contain);
    }
  });

  testWidgets('a ladder with no picture has no box, the others stay in order', (tester) async {
    await draw(tester, IdentityRow(subject: _loaded({'sender_img': 's.png', 'receiver_img': '', 'charge_img': 'c.png'}), showId: false));
    expect(_readingOrder(tester, rtl: false), ['s.png', 'c.png']);
    expect(find.byType(IdentityMarkBox), findsNWidgets(2));
  });

  testWidgets('a user with no level object draws no level box and the rest of the row stays', (tester) async {
    await draw(tester, const IdentityRow(subject: _noLevels));
    expect(find.byType(IdentityMarkBox), findsNothing);
    expect(find.byKey(const ValueKey('identity_id')), findsOneWidget);
  });

  testWidgets('a picture that cannot be loaded takes its box with it: no empty place', (tester) async {
    await draw(
      tester,
      const Row(mainAxisSize: MainAxisSize.min, children: [
        LevelPlate(picture: LevelPicture('bad.png', 3.0), height: 22),
        LevelPlate(picture: LevelPicture('r.png', 3.0), height: 22),
      ]),
    );
    expect(find.byType(IdentityMarkBox), findsNWidgets(2));
    expect(tester.getSize(find.byType(Row)).width, 132);

    // the loader says the first one failed (what the image widget does once its retries are used up)
    final first = tester.widgetList<ImageViewWidget>(find.byType(ImageViewWidget)).first;
    first.detectError!();
    await tester.pump();

    expect(find.byType(IdentityMarkBox), findsOneWidget, reason: 'the failed picture has no box left, only the other one');
    expect(boxes(tester).single, const Size(66, 22));
    expect(tester.getSize(find.byType(Row)).width, 66, reason: 'no empty place beside it');
  });

  test('a blank address is no picture', () {
    expect(levelPicturesOf(_loaded({'sender_img': '  ', 'receiver_img': 'r.png'})).map((p) => p.url), ['r.png']);
  });

  testWidgets('the answer\'s own object gives the two pictures it has, the batched read wins', (tester) async {
    expect(levelPicturesOf(_withLevels).map((p) => p.url), ['files/levels/sender/lv-006.png', 'files/levels/receiver/lv-003.png']);
    final over = _withLevels.withLoaded({
      'levels': {'sender_img': 'new/sender.png', 'sender_aspect': 2.5, 'receiver_img': '', 'charge_img': 'new/charge.png'},
    });
    expect(levelPicturesOf(over), [
      const LevelPicture('new/sender.png', 2.5),
      const LevelPicture('files/levels/receiver/lv-003.png', levelPictureAspect),
      const LevelPicture('new/charge.png', levelPictureAspect),
    ]);
    expect(levelPicturesOf(_noLevels), isEmpty);
  });

  test('a bad shape from the server (zero, negative, text) falls back to the plate shape', () {
    for (final bad in <Object?>[0, -2, 'wide', double.nan, null]) {
      expect(levelPicturesOf(_loaded({'sender_img': 's.png', 'sender_aspect': bad})).single.aspect, levelPictureAspect, reason: '$bad');
    }
  });

  test('the levels marks come after the VIP mark (order 0)', () {
    expect(levelMarksEntry.order, greaterThan(0));
    expect(levelMarksEntry.id, 'levels');
  });

  group('the batched read', () {
    test('30 rows are one call with every id; 51 rows are 50 + 1', () async {
      final calls = <List<String>>[];
      identityDataSources.register(IdentityDataSource(
        id: 'levels',
        order: 10,
        maxBatch: levelsIdentityDataSource.maxBatch,
        load: (ids) async {
          calls.add(ids);
          return {for (final id in ids) id: {'sender_img': 'x.png'}};
        },
      ));
      IdentityDirectory.window = const Duration(milliseconds: 5);
      for (var i = 0; i < 30; i++) {
        IdentityDirectory.instance.watch('u$i');
      }
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(calls.map((c) => c.length), [30]);

      for (var i = 0; i < 51; i++) {
        IdentityDirectory.instance.watch('w$i');
      }
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(calls.map((c) => c.length), [30, 50, 1]);
    });

    test('the repository asks one call with the key user_ids[] and parses the pictures with their shapes', () async {
      final dio = _Dio();
      final out = await LevelsRepositoryImp(dioFactory: dio).levelPictures(['12', '13']);
      expect(dio.calls, hasLength(1));
      expect(dio.calls.single.$1, LevelsEndPoints.levelIdentity);
      expect(dio.calls.single.$2, {'user_ids[]': ['12', '13']});
      expect(out['12'], {'sender_img': 'a.png', 'sender_aspect': 3.1, 'receiver_img': '', 'receiver_aspect': 3.1, 'charge_img': 'c.png', 'charge_aspect': 2.0});
    });

    test('LevelsModule registers the marks and the source', () async {
      await GetIt.instance.reset();
      identityMarks.clear();
      identityDataSources.clear();
      LevelsModule().registerDependencies(GetIt.instance);
      expect(identityMarks.all.map((e) => e.id), contains('levels'));
      expect(identityDataSources.all.map((e) => e.id), contains('levels'));
      await GetIt.instance.reset();
    });
  });
}
