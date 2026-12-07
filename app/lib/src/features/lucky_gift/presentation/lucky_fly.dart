import 'package:flutter/material.dart';

import 'package:general/main.dart' show navKey;
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/presentation/view/component/normal_gift/gift_users.dart';

/// The gift of a lucky round, thrown from the send button to the seat of every
/// recipient, instead of the full-screen banner a normal gift plays.
///
/// The seats come from the place itself (`lucky.seats`, which the room fills
/// with the avatar key of every seated user), so this add-on never names a room
/// and works in any place that seats people. A place that seats nobody, or a
/// seat that is not on screen, simply gets no flight: the win card still tells
/// the sender what the round paid.
abstract final class LuckyFly {
  const LuckyFly._();

  static OverlayEntry? _entry;

  /// The last gift drawn and the last seats it was thrown at. "Beri terus" sends the same gift to
  /// the same seats again, so a repeat press reuses them: it flies at the tap even though the sheet
  /// that held the selection is already closed.
  static String _lastImage = '';
  static List<Rect> _lastTargets = const [];

  static void send({required String image}) {
    if (image.isNotEmpty) {
      _lastImage = image;
    }

    final shot = image.isNotEmpty ? image : _lastImage;
    final overlay = navKey.currentState?.overlay;
    if (overlay == null || shot.isEmpty) {
      return;
    }

    final live = _targets();
    if (live.isNotEmpty) {
      _lastTargets = live;
    }
    final targets = live.isNotEmpty ? live : _lastTargets;
    if (targets.isEmpty) {
      return;
    }

    final screen = overlay.context.size ?? const Size(360, 720);
    final start = Offset(screen.width / 2, screen.height - 40);

    _entry?.remove();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _FlyLayer(
        image: shot,
        start: start,
        targets: targets,
        onDone: () {
          entry.remove();
          if (identical(_entry, entry)) {
            _entry = null;
          }
        },
      ),
    );
    _entry = entry;
    overlay.insert(entry);
  }

  /// Where every selected recipient sits right now, in screen coordinates.
  static List<Rect> _targets() {
    final keyOf =
        Places.read<GlobalKey? Function(String)>('lucky.seats', 'avatarKey');
    if (keyOf == null) {
      return const [];
    }
    final rects = <Rect>[];
    for (final user in GiftUser.userSelected.value.values) {
      final box =
          keyOf(user.userId)?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) {
        continue;
      }
      rects.add(box.localToGlobal(Offset.zero) & box.size);
    }
    return rects;
  }
}

/// One gift per seat, all thrown at once: a short arc from the button to the
/// avatar, growing on the way, gone as it lands.
class _FlyLayer extends StatefulWidget {
  const _FlyLayer({
    required this.image,
    required this.start,
    required this.targets,
    required this.onDone,
  });

  final String image;
  final Offset start;
  final List<Rect> targets;
  final VoidCallback onDone;

  @override
  State<_FlyLayer> createState() => _FlyLayerState();
}

class _FlyLayerState extends State<_FlyLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flight;

  @override
  void initState() {
    super.initState();
    _flight = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    )
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onDone();
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _flight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _flight,
        builder: (context, _) => Stack(
          children: [
            for (final target in widget.targets) _gift(target),
          ],
        ),
      ),
    );
  }

  Widget _gift(Rect target) {
    final t = Curves.easeInOutCubic.transform(_flight.value);
    final end = target.center;
    // The arc: the gift rises before it comes down on the avatar.
    final control = Offset(
      (widget.start.dx + end.dx) / 2,
      (widget.start.dy + end.dy) / 2 - 130,
    );
    final at = _bezier(widget.start, control, end, t);
    final side = 40 + 34 * t;
    // It fades into the avatar over the last tenth of the flight.
    final opacity =
        t > 0.9 ? (1 - (t - 0.9) / 0.1).clamp(0.0, 1.0).toDouble() : 1.0;

    return Positioned(
      left: at.dx - side / 2,
      top: at.dy - side / 2,
      child: Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: (1 - t) * 0.25,
          child: ImageViewWidget(
            url: widget.image,
            width: side,
            height: side,
            boxFit: BoxFit.contain,
          ),
        ),
      ),
    );
  }

  static Offset _bezier(Offset a, Offset control, Offset b, double t) {
    final u = 1 - t;
    return Offset(
      u * u * a.dx + 2 * u * t * control.dx + t * t * b.dx,
      u * u * a.dy + 2 * u * t * control.dy + t * t * b.dy,
    );
  }
}
