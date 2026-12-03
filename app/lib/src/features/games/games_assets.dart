/// Assets owned by the games feature (moved out of the base constants).
/// The panel key of the games icon, the only one: the profile row, the home button, the tab and the loading screen all read it
/// (the server declares it in `Modules/Games/feature.json`, slot `app_icons`).
const String gamesIconKey = 'games.menu.icon';

abstract final class GamesAssets {
  /// The one picture of the games icon (3D): every place that shows it draws [gamesIconKey] over this file.
  static String get tab => "lib/src/features/games/assets/icons/games.webp";
  //
  // //video
  static String get gamesBackground => "lib/src/features/games/assets/videos/games_background.mp4";
  static String get coinPayment => "lib/src/features/games/assets/icons/coin_payment.png";
  static String get reward => "lib/src/features/games/assets/icons/family_detail_reward_cup_ic.png";
}
