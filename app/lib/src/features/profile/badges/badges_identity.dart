import 'package:flutter/material.dart';

import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/core/index.dart';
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
      for (final row in value) {
        if (row is Map) {
          out['${entry.key}'] = Map<String, Object?>.from(row);
          break;
        }
      }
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
    final url = (loaded?['image'] is String ? loaded!['image'] as String : '').trim();
    if (url.isEmpty) return null;
    final raw = loaded?['aspect'];
    final aspect = raw is num && raw.isFinite && raw > 0 ? raw.toDouble() : 1.0;
    return [BadgePlate(url: url, aspect: aspect, height: style.height)];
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
