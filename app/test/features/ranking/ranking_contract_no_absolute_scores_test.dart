// The leaderboards stopped publishing everyone's absolute total (server commit
// ffa0811). `score`, `exp`, `remaining` and friends are ABSENT from a normal
// row — not zero, not empty string: the key is not there.
//
// `gap_to_above` is the opposite case and ships on EVERY row: the step to the
// row directly above is what a board is read for, and the owner asked for it
// on all six boards. It is a difference, never a total.
//
// Two things have to hold, and both used to be broken:
//
//   1. Nothing throws on a row that is missing those keys. The CP board did:
//      `parseValue<double>(json['exp'].toDouble(), 0)` calls `.toDouble()` on
//      the value BEFORE the null guard ever runs, so the first CP board opened
//      after the server deploy would have thrown NoSuchMethodError.
//   2. A missing figure renders as nothing. A model that defaults it to 0 is
//      worse than a crash: it prints a confident, wrong "0" next to a name.
//
// The payloads below are the server contract verbatim.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/ranking/domain/rank_standing.dart';
import 'package:general/src/features/ranking/data/model/ranking_model.dart';
import 'package:general/src/features/ranking/data/model/user_top_model.dart';

/// A row for somebody who is not the reader: identity only.
Map<String, dynamic> plainRow({int rank = 2}) => {
      'user_id': 88,
      'rank': rank,
      'is_me': false,
      'name': 'Someone',
      'avatar': 'a.jpg',
      'frame': '',
      'frame_id': 4,
      'vip_level': 0,
      'vip_level_img': '',
      'sender_level': 0,
      'receiver_level': 0,
      'sender_level_img': '',
      'receiver_level_img': '',
      'color_name': '',
      'country': null,
      'age': 'P',
      'type_user': 0,
      'achievement_images': <dynamic>[],
      'room': null,
    };

Map<String, dynamic> myRow() => {
      ...plainRow(rank: 2),
      'is_me': true,
      'score': 80000,
      'score_text': '80K',
      'gap_to_above': 20001,
      'gap_to_above_text': '20K',
    };

/// A host seen by the owner of their agency: their real figure, plus the step
/// every row on the board carries.
Map<String, dynamic> hostRow() => {
      ...plainRow(rank: 5),
      'score': 12345,
      'score_text': '12.34K',
      'gap_to_above': 800,
    };

void main() {
  group('RankStanding reads a row that carries none of the old keys', () {
    test('a plain row keeps its total to itself', () {
      final s = RankStanding.fromJson(plainRow());

      expect(s.rank, 2);
      expect(s.isMe, isFalse);
      expect(s.score, isNull);
      expect(s.scoreText, isNull);
      expect(s.hasScore, isFalse);
      expect(s.isInformative, isFalse,
          reason: 'a row nobody may see a figure for must render empty, '
              'not a zero');
    });

    test('every row carries the step to the row above it', () {
      // The owner: "I have to see what every one of these people needs to move
      // up." The step is a difference, not a total, and it ships on every row.
      final s = RankStanding.fromJson({...plainRow(), 'gap_to_above': 4500000});

      expect(s.hasScore, isFalse, reason: 'still nobody elses total');
      expect(s.hasGap, isTrue);
      expect(s.gapToAboveText, '4.5M');
      expect(s.isInformative, isTrue);
    });

    test('an empty map parses — nothing in the contract is required', () {
      final s = RankStanding.fromJson(const {});
      expect(s.rank, isNull);
      expect(s.isMe, isFalse);
      expect(s.isInformative, isFalse);
    });

    test('a null object parses', () {
      expect(RankStanding.fromJson(null), const RankStanding());
    });

    test('my own row carries the figure and the one gap', () {
      final s = RankStanding.fromJson(myRow());

      expect(s.isMe, isTrue);
      expect(s.scoreText, '80,000');
      expect(s.gapToAbove, 20001);
      expect(s.gapToAboveText, '20,001');
      expect(s.hasGap, isTrue);
    });

    test('a host row shows the real figure AND the step', () {
      final s = RankStanding.fromJson(hostRow());

      expect(s.hasScore, isTrue,
          reason: 'the agency owner exception: their own hosts real numbers');
      expect(s.scoreText, '12,345',
          reason: 'shortened in the app, at one decimal, from the raw figure - '
              'the server string said 12.34K, and two formatters on one list '
              'is how a board ends up disagreeing with itself');
      expect(s.hasGap, isTrue);
      expect(s.isInformative, isTrue);
    });

    test('first place is a standing, never a figure', () {
      final s = RankStanding.fromJson({
        ...myRow(),
        'rank': 1,
        'gap_to_above': null,
        'gap_to_above_text': null,
      });

      expect(s.isLeader, isTrue);
      expect(s.hasGap, isFalse);
    });

    test('a tie is a gap of exactly 1, printed as the figure it is', () {
      final s = RankStanding.fromJson({
        ...myRow(),
        'gap_to_above': 1,
        'gap_to_above_text': '1',
      });

      expect(s.hasGap, isTrue);
      expect(s.gapToAboveText, '1');
    });

    test('rank 0 is a placeholder row, not first place', () {
      // prepareResponse() pads the podium with a `kong` row: user_id 0, rank 0.
      final s =
          RankStanding.fromJson(const {'user_id': 0, 'rank': 0, 'is_me': false});
      expect(s.isLeader, isFalse);
      expect(s.isRanked, isFalse);
    });

    test('my card off the board says so instead of showing a gap', () {
      // Outside the hydrated list the server sends rank null and no gap
      // rather than running an extra query.
      final s = RankStanding.fromJson(const {
        'rank': null,
        'score': 0,
        'score_text': '0',
        'gap_to_above': null,
        'gap_to_above_text': null,
      }).copyWith(isMe: true);

      expect(s.isRanked, isFalse);
      expect(s.hasGap, isFalse);
      expect(s.isInformative, isTrue,
          reason: 'the reader still gets told they are not on the board');
    });

    test('strings on the wire are still read as numbers', () {
      final s = RankStanding.fromJson(
          const {'rank': '3', 'is_me': 'true', 'gap_to_above': '900'});
      expect(s.rank, 3);
      expect(s.isMe, isTrue);
      expect(s.gapToAbove, 900);
      expect(s.gapToAboveText, '900');
    });
  });

  group('every board model survives the trimmed row', () {
    test('user rows (room / wealth / charm / games / lucky)', () {
      final row = UserTopModel.fromJson(plainRow());

      expect(row.name, 'Someone');
      expect(row.standing.rank, 2);
      expect(row.standing.isInformative, isFalse);
    });

    test('the whole board, including the reader own card', () {
      final board = RankingModel.fromJson({
        'top': [
          {...myRow(), 'rank': 1, 'gap_to_above': null},
          plainRow(rank: 2),
          plainRow(rank: 3),
        ],
        'other': [plainRow(rank: 4), plainRow(rank: 5)],
        'user': const {
          'user_id': 88,
          'sort': '2',
          'rank': 2,
          'score': 80000,
          'score_text': '80K',
          'gap_to_above': 20001,
          'gap_to_above_text': '20K',
        },
      });

      expect(board.usersEntity.first.standing.isLeader, isTrue);
      expect(board.otherUsersEntity.every((e) => !e.standing.hasScore), isTrue,
          reason: 'no absolute total for anyone but the reader');
      // The `user` object has no is_me on the wire; the model supplies it, or
      // the "not ranked yet" line could never appear.
      expect(board.userEntity.standing.isMe, isTrue);
      expect(board.userEntity.standing.gapToAboveText, '20,001');
    });

    test('a board that ships nothing but empty lists', () {
      final board = RankingModel.fromJson(const {});
      expect(board.usersEntity, isEmpty);
      expect(board.otherUsersEntity, isEmpty);
      expect(board.userEntity.standing.isInformative, isFalse);
    });
  });

  // The owner named the shape: "the numbers are written short, like two M and
  // four M". One decimal place, and no decimal at all when that place is zero.
  group('the step still missing is never shown below what it is', () {
    test('a score is floored, a gap is not: the same raw figure reads differently', () {
      final s = RankStanding.fromJson(const {'rank': 2, 'is_me': true, 'score': 1999999, 'gap_to_above': 1999999});
      expect(s.scoreText, '1.9M');
      expect(s.gapToAboveText, '2M');
      expect(RankStanding.abbreviateGap(1999999), '2M');
      expect(RankStanding.abbreviateGap(99999), '99,999');
      expect(RankStanding.absolute(rank: 1, score: 1999999, gap: 1999999).gapToAboveText, '2M');
      expect(RankStanding.absolute(rank: 1, score: 1999999, gap: 1999999).scoreText, '1.9M');
    });
  });

  group('RankStanding.abbreviate is the one place a board figure is shortened',
      () {
    test('small figures in full, big ones shortened and floored, never rounded up', () {
      expect(RankStanding.abbreviate(999), '999');
      expect(RankStanding.abbreviate(1000), '1,000');
      expect(RankStanding.abbreviate(12345), '12,345');
      expect(RankStanding.abbreviate(99999), '99,999');
      expect(RankStanding.abbreviate(100000), '100K');
      expect(RankStanding.abbreviate(1999999), '1.9M');
      expect(RankStanding.abbreviate(2000000), '2M');
      expect(RankStanding.abbreviate(3250000000), '3.2B');
      expect(RankStanding.abbreviate(0), '0');
    });
  });
}
