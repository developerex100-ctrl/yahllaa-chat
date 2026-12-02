// What the ranking screens are given when a test stands in for the server: the board in the shape Modules/Ranking RankingService::
// prepareResponse answers (hydrated rows of transformData, the requester's own card, the three places a board always has), full or with
// nobody on it, and the Dio factory the data layer reads. Shared by the screen tests and the screenshot tool.
import 'dart:async';
import 'dart:convert';

import 'package:general/src/core/index.dart';

/// One hydrated row as transformData leaves it (score keys only where the viewer may see a figure).
Map<String, dynamic> rankingRow(int rank, String name, {int? score, bool isMe = false, String vipImg = '', Object? vipAspect}) => {
      'user_id': 1000 + rank,
      'uid': '${5000 + rank}',
      'rank': rank,
      'is_me': isMe,
      'name': name,
      'avatar': '',
      'frame': '',
      'frame_id': 0,
      if (score != null) 'score': score,
      if (score != null) 'score_text': '$score',
      'gap_to_above': rank == 1 ? null : 1200,
      'gap_to_above_text': rank == 1 ? null : '1.2K',
      'type_user': 0,
      'vip_level': 0,
      'sender_level': 3,
      'receiver_level': 2,
      'vip_level_img': vipImg,
      if (vipAspect != null) 'vip_aspect': vipAspect,
      'sender_level_img': '',
      'receiver_level_img': '',
      'country': null,
      'age': 'P',
      'achievement_images': <dynamic>[],
      'color_name': '',
      'room': null,
    };

/// A place nobody holds, the way prepareResponse fills it (`$kong`): no id, no rank, no name, and no figure and no step.
Map<String, dynamic> rankingBlankPlace() => {
      'user_id': 0,
      'uid': '',
      'rank': 0,
      'is_me': false,
      'name': '',
      'avatar': '',
      'frame': '',
      'frame_id': 0,
      'sender_img': '',
      'reseverimg': '',
      'vip_level': 0,
      'sender_level': 0,
      'receiver_level': 0,
      'vip_level_img': '',
      'sender_level_img': '',
      'receiver_level_img': '',
      'age': 0,
      'type_user': 0,
      'achievement_images': <dynamic>[],
      'color_name': '',
    };

/// The requester's own card, the way prepareResponse builds it for a user who is not on the board (rank null, score 0).
Map<String, dynamic> rankingSelfCard({int? rank, int score = 0}) => {
      'user_id': 77,
      'uid': '700077',
      'name': 'Owner',
      'avatar': '',
      'frame': null,
      'frame_id': null,
      'age': '',
      'rank': rank,
      'score': score,
      'score_text': '$score',
      'gap_to_above': null,
      'gap_to_above_text': null,
      'sender_img': '',
      'vip_level': 0,
      'sender_level': 0,
      'receiver_level': 0,
      'vip_level_img': '',
      'sender_level_img': '',
      'receiver_level_img': '',
      'type_user': 0,
      'country': null,
      'color_name': '',
      'achievement_images': <dynamic>[],
    };

Map<String, dynamic> rankingBoard({required bool full}) => {
      'user': rankingSelfCard(rank: full ? 5 : null, score: full ? 4200 : 0),
      'top': full
          ? [rankingRow(1, 'Layan'), rankingRow(2, 'Dana'), rankingRow(3, 'Rami')]
          : [for (var i = 0; i < 3; i++) rankingBlankPlace()],
      'other': full ? [rankingRow(4, 'Sami'), rankingRow(5, 'Owner', isMe: true, score: 4200)] : <dynamic>[],
      'others_pagination': null,
    };

class RankingServerAdapter implements HttpClientAdapter {
  bool full = true;

  /// A board the test shapes itself (a podium with one name on it), answered for every period instead of the full or the empty one.
  Map<String, dynamic>? board;

  /// While set, every answer waits for it: the screens stay in their loading state.
  Completer<void>? gate;

  /// Every answer is a 500: the screens end in their error state.
  bool fail = false;
  Map<String, dynamic> topUsers = {};

  /// What `ranking/prizes` answers for a board name (the `board` query); a board not here answers 404, like a server without the prizes feature.
  final Map<String, Map<String, dynamic>> prizes = {};

  /// While set, `ranking/prizes` fails like a server that is down (a 503): a failure that may pass, which is not a 404.
  bool prizesDown = false;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    await gate?.future;
    if (fail) {
      return ResponseBody.fromString('{}', 500, headers: {
        Headers.contentTypeHeader: ['application/json'],
      });
    }
    final Object data;
    if (options.path.endsWith('/ranking/prizes')) {
      if (prizesDown) {
        return ResponseBody.fromString('{}', 503, headers: {
          Headers.contentTypeHeader: ['application/json'],
        });
      }
      final answer = prizes[options.queryParameters['board']];
      if (answer == null) {
        return ResponseBody.fromString('{}', 404, headers: {
          Headers.contentTypeHeader: ['application/json'],
        });
      }
      data = answer;
    } else if (options.path.endsWith('/ranking/top_user_ranking')) {
      data = topUsers;
    } else {
      data = board ?? rankingBoard(full: full);
    }
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'message': 'Success', 'data': data}),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class RankingDioFactory implements DioFactory {
  RankingDioFactory(this._dio);
  final Dio _dio;

  @override
  Future<Response<dynamic>> post(String path,
          {dynamic data,
          Map<String, dynamic>? queryParameters,
          Options? options,
          Map<String, dynamic>? headers,
          ProgressCallback? onSendProgress}) =>
      _dio.post(path, data: data, queryParameters: queryParameters, options: options);

  @override
  Future<Response<dynamic>> get(String path,
          {Map<String, dynamic>? queryParameters,
          Options? options,
          Map<String, dynamic>? headers,
          bool forceRefresh = false,
          Duration? cacheDuration,
          ProgressCallback? onSendProgress,
          CancelToken? cancelToken}) =>
      _dio.get(path, queryParameters: queryParameters, options: options);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
