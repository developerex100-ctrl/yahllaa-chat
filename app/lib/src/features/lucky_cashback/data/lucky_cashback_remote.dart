import 'package:general/src/core/index.dart';
import 'package:general/src/features/lucky_cashback/domain/lucky_cashback_outcome.dart';
import 'package:general/src/features/lucky_cashback/lucky_cashback_end_points.dart';
import 'package:general/src/features/lucky_cashback/presentation/lucky_cashback_controller.dart';

/// The lucky cashback calls. The send carries its own `key` in the body (the server answers a repeat of the same key with the round
/// it already wrote, so a retried request is never charged or drawn twice).
class LuckyCashbackRemote {
  LuckyCashbackRemote(this._dio);

  final DioFactory _dio;

  /// One lucky send. Never throws: a refusal or a lost connection comes back as a failed reply with the server's own words.
  Future<LuckyCashbackReply> send(LuckyCashbackRequest request) async {
    final result = await execute<LuckyCashbackOutcome?>(() async {
      final response = await _dio.post(
        LuckyCashbackEndPoints.send,
        data: {
          'place': request.place,
          'place_id': request.placeId,
          'id': request.giftId,
          'toUid': request.recipientIds.toSet().join(','),
          'num': request.units,
          'key': request.nonce,
          'combo_id': request.comboId,
        },
      );
      final body = response.data;
      return LuckyCashbackOutcome.fromJson(body is Map ? body['data'] : null);
    });
    return result.fold(
      (failure) => LuckyCashbackReply.failed(NetworkExceptions.getErrorMessage(failure)),
      (outcome) => outcome == null ? const LuckyCashbackReply.failed('send_failed') : LuckyCashbackReply.done(outcome),
    );
  }

  /// What the panel set (the multipliers, the combo length); null when the call fails (what is in effect stays).
  Future<Map<String, dynamic>?> config() async {
    final result = await execute<Map<String, dynamic>?>(() async {
      final response = await _dio.get(LuckyCashbackEndPoints.config);
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      return data is Map ? Map<String, dynamic>.from(data) : null;
    });
    return result.fold((_) => null, (data) => data);
  }
}
