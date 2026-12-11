import 'package:flutter/material.dart';

import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/core/base/name_mark.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/widgets/identity/identity_directory.dart';
import 'package:general/src/core/widgets/identity/identity_slots.dart';

/// The badge each user on screen shows next to their name, in one call (`GET v2/badges/identity`).
/// A user the server leaves out draws no badge.
Future<Map<String, Map<String, Object?>>> loadBadgeMarks(List<String> userIds) async {
  if (userIds.isEmpty) return const {};
  final response = await di<DioFactory>().get(
    '${EndPoints.baseURL}/v2/badges/identity',
    queryParameters: {'ids': userIds.join(',')},
  );
  final body = response.data;
  final data = body is Map ? body['data'] : null;
  final out = <String, Map<String, Object?>>{};
  if (data is Map) {
    for (final entry in data.entries) {
      final value = entry.value;
      if (value is! List) continue;
      final rows = <Map<String, Object?>>[];
      for (final row in value) {
        if (row is Map) rows.add(Map<String, Object?>.from(row));
      }
      if (rows.isEmpty) continue;
      // every badge the user switched on, in the order the server sent them: the first one stays the plain value
      out['${entry.key}'] = <String, Object?>{...rows.first, 'all': rows};
    }
  }
  return out;
}

/// The badge pictures of the identity rows, read once for every user on screen.
final IdentityDataSource badgesIdentityDataSource = IdentityDataSource(
  id: 'badges',
  order: 11,
  feature: 'lencana',
  maxBatch: 50,
  load: (ids) => loadBadgeMarks(ids),
);

/// The badge of the identity row, drawn at the shape it was uploaded in (a 3:1 badge stays 3:1) and
/// in the row's height, right after the level pictures.
final IdentityMarkEntry badgeMarksEntry = IdentityMarkEntry(
  id: 'badges',
  order: 11,
  feature: 'lencana',
  builder: (context, subject, style) {
    final loaded = subject.loaded['badges'];
    final rows = <Map<String, Object?>>[];
    final all = loaded?['all'];
    if (all is List) {
      for (final row in all) {
        if (row is Map) rows.add(Map<String, Object?>.from(row));
      }
    }
    if (rows.isEmpty && loaded != null) rows.add(loaded);
    final plates = <Widget>[];
    for (final row in rows) {
      // the VIP badge is drawn beside the name, never here
      if (row['vip'] == true) continue;
      final image = row['image'];
      final url = (image is String ? image : '').trim();
      if (url.isEmpty) continue;
      final raw = row['aspect'];
      final aspect = raw is num && raw.isFinite && raw > 0 ? raw.toDouble() : 1.0;
      plates.add(BadgePlate(url: url, aspect: aspect, height: style.height));
    }
    return plates.isEmpty ? null : plates;
  },
);

/// The badge pictures a NAME line draws beside the name, in the order the server sent them: each at the shape it was
/// uploaded in (a 3:1 badge stays 3:1) and at [height]. The identity row skips the badges ([IdentityRow.skipMarks]) so
/// they are drawn once, next to the name, as UTD does.
List<Widget> badgePlatesOf(IdentitySubject subject, {required double height, bool vipOnly = false}) {
  final loaded = subject.loaded['badges'];
  final rows = <Map<String, Object?>>[];
  final all = loaded?['all'];
  if (all is List) {
    for (final row in all) {
      if (row is Map) rows.add(Map<String, Object?>.from(row));
    }
  }
  if (rows.isEmpty && loaded != null) rows.add(loaded);
  final plates = <Widget>[];
  for (final row in rows) {
    // the name line takes only the VIP badge; the identity row takes the rest
    if (vipOnly != (row['vip'] == true)) continue;
    final image = row['image'];
    final url = (image is String ? image : '').trim();
    if (url.isEmpty) continue;
    final raw = row['aspect'];
    final aspect = raw is num && raw.isFinite && raw > 0 ? raw.toDouble() : 1.0;
    plates.add(BadgePlate(url: url, aspect: aspect, height: height));
  }
  return plates;
}

/// The badges beside the NAME (UTD's place): drawn by `NameMarksRow` wherever a name is drawn, and the identity row
/// leaves them out through [IdentityRow.skipMarks] so they never show twice.
final NameMark badgeNameMark = NameMark(
  id: 'badges_vip',
  order: 11,
  feature: 'lencana',
  build: (context, user) {
    final id = user.userId;
    if (id == null || id.isEmpty || identityDataSources.visible().isEmpty) return null;
    final height = user.height ?? IdentityTokens.headerMark;
    return ValueListenableBuilder<Map<String, Map<String, Object?>>>(
      valueListenable: IdentityDirectory.instance.watch(id),
      builder: (context, loaded, _) {
        final plates = badgePlatesOf(IdentitySubject(userId: id, loaded: loaded), height: height, vipOnly: true);
        if (plates.isEmpty) return const SizedBox.shrink();
        return Wrap(
          spacing: 4,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: plates,
        );
      },
    );
  },
);

/// The VIP badge in the identity row, for the surfaces that have no name line of their own (the chat message, the room
/// sheet): there it is drawn right beside the name anyway. The profile rows leave it out with `skipMarks`.
final IdentityMarkEntry vipBadgeMarksEntry = IdentityMarkEntry(
  id: 'badges_vip',
  order: 11,
  feature: 'lencana',
  builder: (context, subject, style) {
    final plates = badgePlatesOf(subject, height: style.height, vipOnly: true);
    return plates.isEmpty ? null : plates;
  },
);

/// One badge picture in the identity row: the height is the row's, the width follows the uploaded shape.
class BadgePlate extends StatelessWidget {
  const BadgePlate({super.key, required this.url, required this.aspect, required this.height});

  final String url;
  final double aspect;
  final double height;

  @override
  Widget build(BuildContext context) {
    final clamped = aspect.clamp(0.4, 6.0);
    return SizedBox(
      height: height,
      width: height * clamped,
      child: Image.network(
        url,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      ),
    );
  }
}
