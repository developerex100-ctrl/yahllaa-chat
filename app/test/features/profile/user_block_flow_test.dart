import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show AppButton, StringManager;
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/features/profile/profile_strings.dart';
import 'package:general/src/features/profile/social/data/data_source/social_remote_data_source.dart';
import 'package:general/src/features/profile/social/social_places.dart';
import 'package:general/src/features/profile/social/social_setup.dart';
import 'package:get_it/get_it.dart';

import 'profile_walk_harness.dart';

class _Dio extends Fake implements DioFactory {
  _Dio(this.body);
  final Object? body;
  final paths = <String>[];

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
    paths.add(path);
    return Response(requestOptions: RequestOptions(path: path), data: body, statusCode: 200);
  }
}

class _Failing extends Fake implements SocialRemoteDataSource {
  @override
  Future<bool> isBlocked({required String userId}) async => throw Exception('offline');
}

/// The `user.block` place the chat and the rooms ask: `confirm` asks first, blocks, tells the lists and (unless told not to) closes
/// the screen; `block` tells the lists; `is_blocked` reads the server's answer and says when the call failed.
void main() {
  setUp(() {
    walkSetUp();
    for (final (place, entry) in socialPlaceEntries(social)) {
      Places.register(place, entry);
    }
  });
  tearDown(walkTearDown);

  Widget page(bool leave) => Scaffold(
        body: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => Places.call('user.block', {'op': 'confirm', 'context': ctx, 'userId': '9', 'leaveScreen': leave}),
            child: const Text('go'),
          ),
        ),
      );

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text(ProfileStrings.sureBlock.tr()), findsOneWidget);
    await tester.tap(find.widgetWithText(AppButton, ProfileStrings.addToBlacklist.tr()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('confirm asks, blocks, tells the lists and closes the screen', (tester) async {
    await pumpWalk(tester, page(true), over: true);
    await confirm(tester);
    expect(social.blockedIds, ['9']);
    expect(social.personBlockedIds, ['9']);
    expect(find.text('go'), findsNothing, reason: 'the screen closed');
  });

  testWidgets('leaveScreen false keeps the screen', (tester) async {
    await pumpWalk(tester, page(false), over: true);
    await confirm(tester);
    expect(social.blockedIds, ['9']);
    expect(find.text('go'), findsOneWidget);
  });

  testWidgets('no is no: cancel blocks nobody and the screen stays', (tester) async {
    await pumpWalk(tester, page(true), over: true);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(StringManager.cancel.tr()));
    await tester.pumpAndSettle();
    expect(social.blockedIds, isEmpty);
    expect(social.personBlockedIds, isEmpty);
    expect(find.text('go'), findsOneWidget);
  });

  testWidgets('a refused block tells the person, does not tell the lists and does not close the screen', (tester) async {
    social.blockError = 'not now';
    await pumpWalk(tester, page(true), over: true);
    await confirm(tester);
    expect(social.personBlockedIds, isEmpty);
    expect(find.text('go'), findsOneWidget);
    expect(find.text('not now'), findsOneWidget);
  });

  test('the block op tells the lists on success and only then', () async {
    expect((await Places.call('user.block', {'op': 'block', 'userId': '7'}))!['ok'], isTrue);
    expect(social.personBlockedIds, ['7']);
    social.blockError = 'no';
    final failed = await Places.call('user.block', {'op': 'block', 'userId': '8'});
    expect(failed!['ok'], isFalse);
    expect(social.personBlockedIds, ['7'], reason: 'a refused block changes no list');
  });

  test('is_blocked reads the data of the answer of the server from the real data source', () async {
    for (final blocked in [true, false]) {
      final dio = _Dio({'status': true, 'message': 'success', 'data': {'is_blocked': blocked}});
      final remote = SocialRemoteDataSourceImp(dioFactory: dio);
      expect(await remote.isBlocked(userId: '12'), blocked);
      expect(dio.paths.single, endsWith('/relations/blocked/check/12'));
    }
  });

  test('a failed is_blocked call answers ok false with the words, never "not blocked"', () async {
    Places.clear();
    final di = GetIt.asNewInstance();
    registerSocialDependencies(di);
    di.unregister<SocialRemoteDataSource>();
    di.registerSingleton<SocialRemoteDataSource>(_Failing());
    final answer = await Places.call('user.block', {'op': 'is_blocked', 'userId': '5'});
    expect(answer!['ok'], isFalse);
    expect((answer['error'] as String).isNotEmpty, isTrue);
    expect(answer['blocked'], isFalse);
  });
}
