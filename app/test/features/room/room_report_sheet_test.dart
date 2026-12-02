import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: implementation_imports
import 'package:easy_localization/src/localization.dart';
// ignore: implementation_imports
import 'package:easy_localization/src/translations.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/component/report/room_report_sheet.dart';
import 'package:general/src/features/room/data/room_report_remote.dart';
import 'package:general/src/features/room/room_end_points.dart';
import 'package:general/src/features/room/room_strings.dart';

/// The report a person files in a room: the room's own sheet and endpoint, no longer the user-safety component's.
class _Dio extends Fake implements DioFactory {
  String? path;
  dynamic data;

  @override
  Future<Response<dynamic>> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
    CancelToken? cancelToken,
  }) async {
    this.path = path;
    this.data = data;
    return Response(requestOptions: RequestOptions(path: path), data: {'message': 'sent'});
  }
}

/// The toast queue is one per process: a toast still showing hides the next one, so every test lets its own end.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <Map<String, String>>[];

  Future<String> fakeSend({
    required String userId,
    required String roomId,
    required String kind,
    required String details,
    String? imagePath,
  }) async {
    calls.add({'userId': userId, 'roomId': roomId, 'kind': kind, 'details': details});
    return 'sent';
  }

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(navigatorKey: navKey, home: const Scaffold(body: SizedBox())),
      ),
    );
    RoomReportSheet.show('42', '4021', send: fakeSend);
    await tester.pumpAndSettle();
  }

  setUp(() {
    calls.clear();
    Localization.load(const Locale('en'), translations: Translations(<String, dynamic>{}));
  });

  testWidgets('the four kinds are listed and a text that is too short sends nothing', (tester) async {
    await open(tester);

    for (final kind in [RoomStrings.reportFunctionProblem, RoomStrings.reportSuggestion, RoomStrings.reportRecharge, StringManager.other]) {
      expect(find.text(kind), findsOneWidget);
    }

    await tester.enterText(find.byType(TextField), 'short');
    await tester.tap(find.text(StringManager.report).last);
    await tester.pump();

    expect(calls, isEmpty);
  });

  testWidgets('the chosen kind goes as its key with the person, the room and the words', (tester) async {
    await open(tester);

    await tester.tap(find.text(RoomStrings.reportSuggestion));
    await tester.enterText(find.byType(TextField), 'He keeps shouting at everyone');
    await tester.tap(find.text(StringManager.report).last);
    await tester.pump();

    expect(calls, [
      {'userId': '42', 'roomId': '4021', 'kind': 'suggestion', 'details': 'He keeps shouting at everyone'},
    ]);
  });

  testWidgets('a send that throws leaves the sheet open and tells the person', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(navigatorKey: navKey, home: const Scaffold(body: SizedBox())),
      ),
    );
    RoomReportSheet.show('42', '4021', send: ({required userId, required roomId, required kind, required details, imagePath}) async => throw Exception('refused'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'He keeps shouting at everyone');
    await tester.tap(find.text(StringManager.report).last);
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(find.byType(RoomReportSheet), findsOneWidget);
    expect(find.text(NetworkExceptions.getErrorMessage(NetworkExceptions.getDioException(Exception('refused'))).tr()), findsWidgets);
  });

  test('the call posts the report to the room endpoint with the four fields', () async {
    final dio = _Dio();

    final message = await RoomReportApi(dio).send(userId: '42', roomId: '4021', kind: 'suggestion', details: 'He keeps shouting at everyone');

    expect(message, 'sent');
    expect(dio.path, RoomEndPoints.reportUser);
    final fields = {for (final f in (dio.data as FormData).fields) f.key: f.value};
    expect(fields, {'id': '42', 'room_id': '4021', 'type_report': 'suggestion', 'report_content': 'He keeps shouting at everyone'});
  });

  test('the call is the room\'s own and the room code no longer reaches the user-safety component', () {
    expect(RoomEndPoints.reportUser, endsWith('/rooms/report-user'));

    final room = Directory('lib/src/features/room');
    final offenders = room
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && f.readAsStringSync().contains('components/user_safety'))
        .map((f) => f.path)
        .toList();
    expect(offenders, isEmpty);
    expect(File('lib/src/features/room/feature.yaml').readAsStringSync(), isNot(contains('user_safety')));
  });
}
