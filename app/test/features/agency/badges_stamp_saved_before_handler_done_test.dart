// The badges handler must not finish before the badges stamp is on disk.
//
// A fire-and-forget `agencyStamp.save()` let the handler (and whoever waits on
// it: a close, a logout teardown, a test tearDown) run ahead of the Hive write,
// so the write raced the box being closed or its directory being removed.
//
// The stamps box is left closed on purpose: the save then has to open it
// (real file IO, not microtasks), so a handler that does not wait for the save
// is seen finishing with the box still closed. The check runs inside
// `onDone`, the moment the handler completes, with no event-loop gap.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/agency/agency_keys.dart';
import 'package:general/src/features/agency/agency_stamp.dart';
import 'package:general/src/features/agency/data/model/agency_badge_model.dart';
import 'package:general/src/features/agency/domain/base_repository/agency_base_repository.dart';
import 'package:general/src/features/agency/domain/use_case/get_agency_badges_uc.dart';
import 'package:general/src/features/agency/presentation/badges_sync/get_agency_badges_bloc.dart';

class _FakeAgencyRepo implements AgencyBaseRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('repo must not be called in this test');
}

class _FakeAgencyBadgesUC extends GetAgencyBadgesUc {
  _FakeAgencyBadgesUC(this.badges) : super(_FakeAgencyRepo());
  final List<AgencyBadgeModel> badges;

  @override
  ResultFuture<List<AgencyBadgeModel>> call() async => Right(badges);
}

/// What was on the boxes at the instant the handler completed.
class _Seen {
  bool done = false;
  Object? error;
  bool stampsBoxOpen = false;
  int? stamp;
  String? badgesCache;
}

class _ObservedBadgesBloc extends GetAgencyBadgesBloc {
  _ObservedBadgesBloc(super.uc, this.seen);
  final _Seen seen;

  @override
  void onDone(BaseAgencyBadgesEvent event,
      [Object? error, StackTrace? stackTrace]) {
    super.onDone(event, error, stackTrace);
    seen
      ..done = true
      ..error = error
      ..stampsBoxOpen = Hive.isBoxOpen(KeysManager.Last_Time_Cache_Box)
      ..stamp = seen.stampsBoxOpen
          ? Hive.box(KeysManager.Last_Time_Cache_Box).get(agencyStamp.key)
              as int?
          : null
      ..badgesCache = Hive.isBoxOpen(AgencyKeys.badgesBox)
          ? Hive.box(AgencyKeys.badgesBox).get(AgencyKeys.badgesKey) as String?
          : null;
  }
}

Future<void> _untilDone(_Seen seen) async {
  while (!seen.done) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('agency_stamp_await');
    Hive.init(tempDir.path);
    await Hive.openBox(AgencyKeys.badgesBox);
    expect(Hive.isBoxOpen(KeysManager.Last_Time_Cache_Box), isFalse,
        reason: 'precondition: the save must open the stamps box itself');
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  for (final badges in [
    const <AgencyBadgeModel>[],
    const [AgencyBadgeModel(id: 7, image: 'b.png')],
  ]) {
    test(
        'handler completes only after the badges stamp is saved '
        '(${badges.length} badges)', () async {
      final seen = _Seen();
      final before = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
      final bloc = _ObservedBadgesBloc(_FakeAgencyBadgesUC(badges), seen);

      bloc.add(GetAgencyBadgesEvent());
      await _untilDone(seen).timeout(const Duration(seconds: 10));

      expect(seen.error, isNull);
      expect(bloc.state.requestState, RequestState.loaded);
      expect(seen.stampsBoxOpen, isTrue,
          reason: 'the handler finished before the stamp save opened its box');
      expect(seen.stamp, isNotNull,
          reason: 'the handler finished before the stamp was written');
      expect(seen.stamp, greaterThanOrEqualTo(before));
      if (badges.isNotEmpty) {
        expect(seen.badgesCache, contains('"type":7'),
            reason: 'the badges cache is written before the handler ends');
      }

      await bloc.close();
    });
  }
}
