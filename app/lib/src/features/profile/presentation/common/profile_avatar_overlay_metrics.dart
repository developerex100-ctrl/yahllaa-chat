/// One ratio between an avatar's diameter and the box its overlay art is drawn
/// in, for every place a dressed avatar appears (profile page, header art, the
/// visitor header, the Me Looks grid).
///
/// Owner order 12-04: the frame must sit *flush* on the photo, with no visible
/// ring of empty space between the art and the face. The room's profile sheet
/// (photo 80, frame 125) already reads that way, so its 125 / 80 is the one
/// ratio every profile surface uses; a place that draws the frame at a wider
/// ratio (the old 130 / 75) leaves that gap and shows the ring smaller than the
/// photo circle.
class ProfileAvatarOverlayMetrics {
  ProfileAvatarOverlayMetrics._();

  static const double ratio = 125 / 80;

  static double overlayFor(double avatarDiameter) => avatarDiameter * ratio;
}
