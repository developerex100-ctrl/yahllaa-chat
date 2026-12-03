import 'package:general/src/core/index.dart';

class GameCardItem extends StatelessWidget {
  const GameCardItem({
    super.key,
    required this.title,
    required this.img,
    this.nameScrim = false,
  });

  final String img;
  final String title;

  /// Darkens the foot of the card under the name, so the white name keeps 4.5:1 on any picture, a white one too.
  final bool nameScrim;

  /// The darkness the scrim reaches where the name sits (the foot of the card).
  static const double nameScrimAlpha = 0.8;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 100.h,
      child: Stack(
        alignment: AlignmentDirectional.center,
        children: [
          ClipRRect(
            borderRadius: 10.radius,
            child: ClipPath(
              clipper: TriangleClipper(),
              child: Stack(
                alignment: AlignmentDirectional.center,
                children: [
                  ImageViewWidget(
                    url: img,
                    height: 100.h,
                    boxFit: BoxFit.fill,
                    width: 100.w,
                    radius: 10,
                  ),
                  Container(
                    decoration: BoxDecoration(
                      boxShadow: [
                        BoxShadow(
                          color: AppRole.shadow(0.6),
                          spreadRadius: 7,
                          blurRadius: 8,
                          offset: const Offset(0, 15),
                        ),
                      ],
                      borderRadius: 3.radius,
                    ),
                    height: 87.0.h,
                    width: 87.0.w,
                  ),
                ],
              ),
            ),
          ),
          // the scrim covers the picture only (the picture is 100 wide, centred in its cell) and the scrim is rounded like it (no square corner)
          if (nameScrim)
            Center(
              child: SizedBox(
                width: 100.w,
                height: 100.h,
                child: const GameNameScrim(),
              ),
            ),
          Positioned(
            left: 7.5.w,
            right: 7.5.w,
            child: SizedBox(
              height: 100.h,
              // width: 75.w,
              child: Column(
                children: [
                  ImageViewWidget(
                    url: img,
                    height: 60.h,
                    width: 60.w,
                    radius: 10,
                    border: Border.all(
                      width: 2,
                      color: AppRole.onDark.withValues(alpha: 0.4),
                    ),
                  ),
                  10.hBox,
                  TextWidget(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.bodySmall.w600.colorExt(AppRole.onDark),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The dark gradient at the foot of a game card: clear above the middle, [GameCardItem.nameScrimAlpha] where the name sits.
class GameNameScrim extends StatelessWidget {
  const GameNameScrim({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      key: const ValueKey('game_name_scrim'),
      decoration: BoxDecoration(
        borderRadius: 10.radius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.4, 0.68, 1],
          colors: [
            AppRole.shadow(0),
            AppRole.shadow(GameCardItem.nameScrimAlpha),
            AppRole.shadow(GameCardItem.nameScrimAlpha),
          ],
        ),
      ),
    ),
  );
}

class TriangleClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    Path path = Path();
    path.moveTo(size.width, 0);
    path.quadraticBezierTo(size.width - 10, 0, 0, size.height / 3);
    path.quadraticBezierTo(20, size.height / 3, 0, size.height / 3);
    path.lineTo(0, size.height / 3);
    path.lineTo(0, size.height);
    path.lineTo(size.width, size.height);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}
