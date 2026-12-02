import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/core/ui/ui.dart';
import 'package:general/src/features/chats/data/contact_discovery_service.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/contacts_loading_widget.dart';

Widget _host(double progress) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: ContactsProgressBar(progress: progress))),
    );

class _Dio extends Fake implements DioFactory {
  final List<List<String>> batches = [];

  @override
  Future<Response<dynamic>> post(String path, {dynamic data, Map<String, dynamic>? queryParameters, Options? options, Map<String, dynamic>? headers, ProgressCallback? onSendProgress}) async {
    final phones = List<String>.from((data as Map)['phones'] as List);
    batches.add(phones);
    return Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 200, data: {'data': <Map>[]});
  }
}

class _SilentDio extends Fake implements DioFactory {
  @override
  Future<Response<dynamic>> post(String path, {dynamic data, Map<String, dynamic>? queryParameters, Options? options, Map<String, dynamic>? headers, ProgressCallback? onSendProgress}) =>
      Completer<Response<dynamic>>().future;
}

const _channel = MethodChannel('github.com/QuisApp/flutter_contacts');

void _addressBook(int count) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (call) async {
    if (call.method == 'requestPermission') return true;
    if (call.method == 'select') {
      return [
        for (var i = 0; i < count; i++)
          {
            'id': '$i',
            'displayName': 'Contact $i',
            'phones': [
              {'number': '+20${1000000000 + i}', 'normalizedNumber': '', 'label': 'mobile', 'customLabel': '', 'isPrimary': false},
            ],
          },
      ];
    }
    return null;
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null));

  test('1200 numbers go in 3 requests, none over 500 phones (the server refuses a batch over 2000)', () async {
    _addressBook(1200);
    final dio = _Dio();
    await ContactDiscoveryService(dio).discover();

    expect(dio.batches.length, 3);
    expect(dio.batches.map((b) => b.length).reduce((a, b) => a > b ? a : b), lessThanOrEqualTo(500));
    expect(dio.batches.expand((b) => b).toSet().length, 1200, reason: 'every number is sent once');
  });

  test('a sweep that takes longer than its overall limit ends in the timeout failure, not a spinner', () async {
    _addressBook(1200);

    await expectLater(
      ContactDiscoveryService(_SilentDio(), overallLimit: const Duration(milliseconds: 50)).discover(),
      throwsA(isA<ContactsDiscoveryException>().having((e) => e.failure, 'failure', ContactsFailure.timeout)),
    );
  });

  test('the progress only rises: the read share, one step per answered batch, and it ends on 1.0', () async {
    _addressBook(1200);
    final seen = <double>[];
    await ContactDiscoveryService(_Dio()).discover(onProgress: seen.add);

    expect(seen.first, 0);
    expect(seen[1], ContactDiscoveryService.readShare);
    expect(seen.length, 5, reason: '0, the read, then three batches');
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i], greaterThan(seen[i - 1]));
    }
    expect(seen.last, closeTo(1.0, 1e-9));
  });

  testWidgets('the contacts bar fills with the real progress and prints the percentage', (tester) async {
    await tester.pumpWidget(_host(0.1));
    expect(find.text('10%'), findsOneWidget);
    expect(tester.widget<AppProgress>(find.byType(AppProgress)).value, 0.1);

    await tester.pumpWidget(_host(0.55));
    expect(find.text('55%'), findsOneWidget);
    expect(tester.widget<AppProgress>(find.byType(AppProgress)).value, 0.55);

    await tester.pumpWidget(_host(1));
    expect(find.text('100%'), findsOneWidget);
  });

  test('the phone key is the last ten digits, short numbers identify nobody', () {
    expect(ContactDiscoveryService.phoneKey('+20 101 234-5678'), '1012345678');
    expect(ContactDiscoveryService.phoneKey('01012345678'), '1012345678');
    expect(ContactDiscoveryService.phoneKey('12345'), isNull);
    expect(ContactDiscoveryService.phoneKey('1234567'), '1234567');
  });

  test('a failed batch says why: timeout, offline, server answer, or unknown', () {
    DioException e(DioExceptionType t, {int? status}) => DioException(
          requestOptions: RequestOptions(path: '/contacts/match'),
          type: t,
          response: status == null ? null : Response(requestOptions: RequestOptions(path: '/x'), statusCode: status),
        );
    expect(ContactsDiscoveryException.from(e(DioExceptionType.receiveTimeout)).failure, ContactsFailure.timeout);
    expect(ContactsDiscoveryException.from(e(DioExceptionType.connectionError)).failure, ContactsFailure.offline);
    expect(ContactsDiscoveryException.from(e(DioExceptionType.badResponse, status: 422)).failure, ContactsFailure.server);
    expect(ContactsDiscoveryException.from(StateError('x')).failure, ContactsFailure.unknown);
  });
}
