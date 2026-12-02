import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/social/friend_requests/friend_requests_screen.dart';
import 'package:general/src/features/profile/social/friend_requests/friend_requests_service.dart';
import 'package:general/src/features/profile/social/presentation/social_service.dart';
import 'package:general/src/features/profile/social/social_places.dart';

/// A server that keeps one pair's state and answers the way the friend-requests endpoints do.
class _Server extends Fake implements DioFactory {
  _Server({this.state = 'none', this.requestId, this.refuseWith});

  String state;
  int? requestId;
  int? refuseWith;
  final posts = <String>[];
  final bodies = <Object?>[];
  List<Map<String, Object?>> received = [];
  Future<void>? hold;
  bool failGet = false;

  Response<dynamic> _ok(String path, Object? data, {Map<String, Object?> extra = const {}}) => Response<dynamic>(
        requestOptions: RequestOptions(path: path),
        data: {'success': true, 'message': 'ok', 'data': data, ...extra},
      );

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
    if (failGet) throw DioException(requestOptions: RequestOptions(path: path), type: DioExceptionType.connectionError);
    if (path.contains('/status/')) return _ok(path, {'state': state, 'request_id': requestId});
    if (path.contains('unseen-count')) return _ok(path, {'count': received.length});
    if (path.contains('type=received')) {
      return _ok(path, received, extra: {'paginates': {'meta': {'current_page': 1, 'last_page': 1}}});
    }
    return _ok(path, []);
  }

  @override
  Future<Response<dynamic>> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    ProgressCallback? onSendProgress,
  }) async {
    posts.add(path);
    bodies.add(data);
    if (hold != null) await hold;
    if (refuseWith != null) {
      throw DioException(
        requestOptions: RequestOptions(path: path),
        response: Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: refuseWith, data: {'success': false, 'message': 'refused'}),
        type: DioExceptionType.badResponse,
      );
    }
    if (path.endsWith('/friend-requests')) {
      state = 'sent';
      requestId = 9;
    } else if (path.endsWith('/accept')) {
      state = 'friends';
      requestId = null;
      received = [];
    } else if (path.endsWith('/cancel') || path.endsWith('/decline')) {
      state = 'none';
      requestId = null;
      received = [];
    }
    return _ok(path, {'state': state});
  }
}

Map<String, Object?> _row(int id, int userId, String name) => {
      'id': id,
      'type': 'received',
      'seen': false,
      'user': {'id': userId, 'name': name, 'profile': {'image': ''}},
    };

void main() {
  tearDown(Places.clear);

  test('sending asks the server for that person and the state follows the answer', () async {
    final server = _Server();
    final service = FriendRequestsService(server);

    final outcome = await service.send('7');

    expect(outcome.ok, isTrue);
    expect(server.posts.single, endsWith('/friend-requests'));
    expect(server.bodies.single, {'user_id': '7'});
    expect(service.relationOf('7').value.state, FriendState.sent);
    expect(service.relationOf('7').value.requestId, 9);
  });

  test('accepting from a person who did not ask sends nothing', () async {
    final server = _Server(); // nobody asked
    final service = FriendRequestsService(server);

    final outcome = await service.acceptFrom('7');

    expect(outcome.ok, isFalse);
    expect(server.posts, isEmpty);
  });

  test('accepting a request that came to me posts to its id and ends as friends', () async {
    final server = _Server(state: 'received', requestId: 5);
    final service = FriendRequestsService(server);

    final outcome = await service.acceptFrom('7');

    expect(outcome.ok, isTrue);
    expect(server.posts.single, endsWith('/friend-requests/5/accept'));
    expect(service.relationOf('7').value.state, FriendState.friends);
  });

  test('a refusal comes back as the server words, and the state is read again', () async {
    final server = _Server(state: 'none', refuseWith: 403);
    final service = FriendRequestsService(server);

    final outcome = await service.send('7');

    expect(outcome.ok, isFalse);
    expect(outcome.error, 'refused');
    expect(service.relationOf('7').value.state, FriendState.none);
  });

  test('before the server answers, and after an answer that failed, the state is unknown, not none', () async {
    final server = _Server(state: 'none')..failGet = true;
    final service = FriendRequestsService(server);

    expect(service.relationOf('7').value.state, FriendState.unknown);
    expect((await service.refresh('7')).state, FriendState.unknown);
    expect(service.relationOf('7').value.state, FriendState.unknown);

    server.failGet = false;
    await service.refresh('7');
    expect(service.relationOf('7').value.state, FriendState.none);
  });

  test('cancelling takes back only a request I sent', () async {
    final server = _Server(state: 'received', requestId: 5);
    final service = FriendRequestsService(server);

    expect((await service.cancelTo('7')).ok, isFalse);
    expect(server.posts, isEmpty);

    server.state = 'sent';
    expect((await service.cancelTo('7')).ok, isTrue);
    expect(server.posts.single, endsWith('/friend-requests/5/cancel'));
  });

  test('the list reads the people of the page', () async {
    final server = _Server()..received = [_row(1, 7, 'Layla'), _row(2, 8, 'Omar')];
    final page = await FriendRequestsService(server).list(sent: false);

    expect(page.items.map((e) => e.user.name), ['Layla', 'Omar']);
    expect(page.items.first.id, 1);
    expect(page.lastPage, 1);
  });

  test('social.friendship tells the state as plain data and runs send / accept through the place', () async {
    final server = _Server(state: 'received', requestId: 5);
    final service = FriendRequestsService(server);
    for (final (place, entry) in socialPlaceEntries(SocialService(follow: () => throw UnimplementedError(), lists: () => throw UnimplementedError()), () => service)) {
      Places.register(place, entry);
    }

    final relation = Places.read<ValueListenable<Map<String, Object?>> Function(String)>('social.friendship', 'relation')!('7');
    await service.refresh('7');
    expect(relation.value, {'state': 'received', 'requestId': 5});

    final outcome = await PlaceActions.run('social.friendship', {'op': 'accept', 'userId': '7'});
    expect(outcome.ok, isTrue);
    expect(relation.value['state'], 'friends');
  });

  testWidgets('the page lists the requests to me and accepting one posts it and takes it off the list', (tester) async {
    final server = _Server(state: 'received', requestId: 5)..received = [_row(5, 7, 'Layla')];
    final service = FriendRequestsService(server);
    if (di.isRegistered<FriendRequestsService>()) di.unregister<FriendRequestsService>();
    di.registerSingleton<FriendRequestsService>(service);
    addTearDown(() => di.unregister<FriendRequestsService>());

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: FriendRequestsScreen()),
    ));
    await tester.pump();
    await tester.pump();

    expect(find.text('Layla'), findsOneWidget);
    expect(server.posts, contains(endsWith('/friend-requests/seen')));

    await tester.tap(find.text('Accept request'));
    await tester.pump();
    await tester.pump();

    expect(server.posts, contains(endsWith('/friend-requests/5/accept')));
    expect(find.text('Layla'), findsNothing);
  });

  testWidgets('a row answered twice in a row posts once: its buttons are off while the answer is on its way', (tester) async {
    final release = Completer<void>();
    final server = _Server(state: 'received', requestId: 5)
      ..received = [_row(5, 7, 'Layla')]
      ..hold = release.future;
    final service = FriendRequestsService(server);
    if (di.isRegistered<FriendRequestsService>()) di.unregister<FriendRequestsService>();
    di.registerSingleton<FriendRequestsService>(service);
    addTearDown(() => di.unregister<FriendRequestsService>());

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: FriendRequestsScreen()),
    ));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('Accept request'));
    await tester.pump();
    await tester.tap(find.text('Accept request'), warnIfMissed: false);
    await tester.tap(find.text('Decline request'), warnIfMissed: false);
    await tester.pump();

    expect(server.posts.where((p) => p.contains('/friend-requests/5/')), hasLength(1));

    release.complete();
    await tester.pump();
    await tester.pump();
  });
}
