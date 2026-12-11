import 'package:flutter/material.dart';

import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/core/base/name_mark.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/widgets/identity/identity_directory.dart';
import 'package:general/src/core/widgets/identity/identity_slots.dart';

/// The VIP title each user on screen shows next to their name, in one call (`GET v2/vip/identity`).
/// A user without a VIP (or whose VIP has no title) is left out and draws nothing.
Future<Map<String, Map<String, Object?>>> loadVipTitles(List<String> userIds) async {
  if (userIds.isEmpty) return const {};
  final response = await di<DioFactory>().get(
    '${EndPoints.baseURL}/v2/vip/identity',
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

/// The VIP titles of the identity rows, read once for every user on screen.
final IdentityDataSource vipTitleDataSource = IdentityDataSource(
  id: 'vip_title',
  order: 12,
  feature: 'vipcenter',
  maxBatch: 50,
  load: (ids) => loadVipTitles(ids),
);

/// The title of the identity row: right after the badge. A picture keeps the shape it was uploaded in at the row's
/// height; a title written as text shows as gold text.
final IdentityMarkEntry vipTitleEntry = IdentityMarkEntry(
  id: 'vip_title',
  order: 12,
  feature: 'vipcenter',
  builder: (context, subject, style) {
    final loaded = subject.loaded['vip_title'];
    final url = (loaded?['image'] is String ? loaded!['image'] as String : '').trim();
    final text = (loaded?['text'] is String ? loaded!['text'] as String : '').trim();
    if (url.isNotEmpty) return [VipTitlePlate(url: url, height: style.height)];
    if (text.isNotEmpty) return [VipTitleText(text: text, height: style.height)];
    return null;
  },
);

/// The VIP title beside the NAME (with the VIP badge), as UTD draws it; the identity row leaves it out through `skipMarks`
/// on the profile, and draws it in its own row where there is no name line (the chat message, the room sheet).
final NameMark vipTitleNameMark = NameMark(
  id: 'vip_title',
  order: 12,
  feature: 'vipcenter',
  build: (context, user) {
    final id = user.userId;
    if (id == null || id.isEmpty || identityDataSources.visible().isEmpty) return null;
    final height = user.height ?? IdentityTokens.headerMark;
    return ValueListenableBuilder<Map<String, Map<String, Object?>>>(
      valueListenable: IdentityDirectory.instance.watch(id),
      builder: (context, loaded, _) {
        final row = loaded['vip_title'];
        final url = (row?['image'] is String ? row!['image'] as String : '').trim();
        final text = (row?['text'] is String ? row!['text'] as String : '').trim();
        if (url.isNotEmpty) return VipTitlePlate(url: url, height: height);
        if (text.isNotEmpty) return VipTitleText(text: text, height: height);
        return const SizedBox.shrink();
      },
    );
  },
);

/// A title picture: the height is the row's, the width follows the uploaded shape (clamped so a thin line never takes the row).
class VipTitlePlate extends StatefulWidget {
  const VipTitlePlate({super.key, required this.url, required this.height});
  final String url; final double height;
  @override
  State<VipTitlePlate> createState() => _VipTitlePlateState();
}

class _VipTitlePlateState extends State<VipTitlePlate> {
  double _aspect = 3.0;
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener((info, _) {
    final w = info.image.width.toDouble(), h = info.image.height.toDouble();
    if (h > 0 && mounted) setState(() => _aspect = (w / h).clamp(0.4, 6.0));
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stream?.removeListener(_listener);
    _stream = NetworkImage(widget.url).resolve(createLocalImageConfiguration(context))..addListener(_listener);
  }

  @override
  void dispose() { _stream?.removeListener(_listener); super.dispose(); }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: widget.height, width: widget.height * _aspect,
        child: Image.network(widget.url, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
      );
}

class VipTitleText extends StatelessWidget {
  const VipTitleText({super.key, required this.text, required this.height});
  final String text; final double height;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: height * 6, maxHeight: height),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, maxLines: 1, style: const TextStyle(color: Color(0xFFF7DD9C), fontWeight: FontWeight.w800, letterSpacing: .4)),
        ),
      );
}
