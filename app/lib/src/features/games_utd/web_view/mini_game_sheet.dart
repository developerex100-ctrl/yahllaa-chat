import 'package:general/src/core/index.dart';

/// Mini game mode (owner 2026-11-23): a game opened over another screen plays in a sheet from the bottom, a little more than half the
/// screen and less than two thirds, so the screen above it stays in sight and keeps going. The game fills the sheet from its top edge:
/// no title and no close button (owner 2026-11-23, after trying it); the game's own back button (closeGame) and the device's back key
/// close it.
class MiniGameSheet extends StatelessWidget {
  const MiniGameSheet({super.key, required this.child});

  /// The game (the provider's web view).
  final Widget child;

  /// The share of the screen the sheet never goes under, and never over.
  static const double minShare = 0.60;
  static const double maxShare = 0.65;

  /// The provider's mini layout is 750 x 1044 (the HD half link): the sheet takes that shape when it fits between the two shares, and
  /// the nearest share when it does not (a short or a very long screen).
  static double heightFor(Size screen) =>
      (screen.width * 1044 / 750).clamp(screen.height * minShare, screen.height * maxShare);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: heightFor(MediaQuery.sizeOf(context)),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppRole.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet.r)),
      ),
      child: SafeArea(top: false, child: child),
    );
  }
}
