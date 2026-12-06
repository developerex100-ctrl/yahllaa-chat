import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/handle_return.dart';
import 'package:general/src/features/agency/domain/entity/agency_search_entity.dart';

/// SCROLLING THE AGENCY LIST MUST NOT SHOW THE SAME AGENCY TWICE.
///
/// `handlePaginationResponse` merges a new page into the list already on screen
/// and leans on a `Set` to drop repeats:
///
///     final Set<T> uniqueItems = Set<T>.from(currentList);
///     uniqueItems.addAll(result);
///
/// A `Set` dedupes with `==`/`hashCode`. `AgenciesEntity` and
/// `AgencyMastersEntity` had neither, so every object was unique by reference
/// and the Set removed nothing — the same agency stacked up once per page load.
/// That was invisible only because the backend kept re-serving page one
/// (fixed separately in AgencyRepository::getAgencyByFilter), which made every
/// merge a no-op replacement rather than an append.
///
/// The equality is keyed on `id` ALONE, and that part matters as much as having
/// equality at all: the mutable fields on this very screen (`isJoinRequest`
/// flips when you join, `totalMembers` moves as people come and go) would make
/// a field-wise `==` see the updated row as a different agency and put the
/// duplicates straight back.
void main() {
  AgenciesEntity agency(int id, {String? name, bool joined = false, int? members}) =>
      AgenciesEntity(
        id: id,
        name: name ?? 'Agency $id',
        isJoinRequest: joined,
        totalMembers: members,
      );

  group('AgenciesEntity identity', () {
    test('same id is the same agency, whatever else moved', () {
      expect(agency(7), agency(7));
      expect(
        agency(7, name: 'Renamed', joined: true, members: 99),
        agency(7, name: 'Agency 7', joined: false, members: 3),
        reason: 'joining or a member-count change must not fork the identity',
      );
      expect(agency(7).hashCode, agency(7, joined: true).hashCode);
    });

    test('different ids stay different', () {
      expect(agency(7), isNot(agency(8)));
    });

    test('copyWith keeps the identity it started with', () {
      final joined = agency(7).copyWith(isJoinRequest: true, totalMembers: 12);
      expect(joined, agency(7));
    });
  });

  group('AgencyMastersEntity identity', () {
    test('same id is the same master, whatever else moved', () {
      expect(
        const AgencyMastersEntity(id: 3, name: 'A', totalMember: 1),
        const AgencyMastersEntity(id: 3, name: 'B', totalMember: 50),
      );
      expect(
        const AgencyMastersEntity(id: 3),
        isNot(const AgencyMastersEntity(id: 4)),
      );
    });
  });

  group('page merging', () {
    test('page 2 appends and nothing repeats', () {
      final page1 = [agency(1), agency(2), agency(3)];
      final page2 = [agency(4), agency(5)];

      final merged = handlePaginationResponse<AgenciesEntity>(
        result: page2,
        currentList: page1,
        currentPage: 2,
      );

      expect(merged.map((a) => a.id), containsAll([1, 2, 3, 4, 5]));
      expect(merged.length, 5);
    });

    test('a page that overlaps the previous one collapses instead of doubling',
        () {
      final page1 = [agency(1), agency(2), agency(3)];
      // The overlap carries a DIFFERENT member count — the realistic case, and
      // the one a field-wise equality would fail to collapse.
      final page2 = [agency(3, members: 41), agency(4)];

      final merged = handlePaginationResponse<AgenciesEntity>(
        result: page2,
        currentList: page1,
        currentPage: 2,
      );

      final ids = merged.map((a) => a.id).toList();
      expect(ids.length, ids.toSet().length, reason: 'a duplicate got through');
      expect(ids, containsAll([1, 2, 3, 4]));
      expect(merged.length, 4);
    });

    test('re-serving page one wholesale adds nothing (the old backend bug)', () {
      final page1 = [agency(1), agency(2), agency(3)];

      final merged = handlePaginationResponse<AgenciesEntity>(
        result: [agency(1), agency(2), agency(3)],
        currentList: page1,
        currentPage: 2,
      );

      expect(merged.length, 3, reason: 'the list tripled before equality existed');
    });

    test('page 1 always replaces — a fresh search never inherits old rows', () {
      final merged = handlePaginationResponse<AgenciesEntity>(
        result: [agency(9)],
        currentList: [agency(1), agency(2)],
        currentPage: 1,
      );

      expect(merged.map((a) => a.id), [9]);
    });

    test('a null page leaves the list exactly as it was', () {
      final current = [agency(1), agency(2)];
      final merged = handlePaginationResponse<AgenciesEntity>(
        result: null,
        currentList: current,
        currentPage: 2,
      );
      expect(merged.map((a) => a.id), [1, 2]);
    });
  });
}
