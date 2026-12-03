import 'package:general/src/core/index.dart';

/// Single source of truth for the "can this user open games?" decision on the
/// client.
///
/// The full access policy (allowed roles OR min level OR min recharge, plus the
/// VIP / manager / agency bypass and the legacy level fallback) is computed
/// server-side in `UserHandling::canPlay` and shipped on every `/my-data` fetch
/// as `game_available`. The client does not have the raw inputs, so re-deriving
/// the decision here would be incomplete and could diverge from the server gate.
/// We therefore consume the authoritative flag instead of recomputing it.
///
/// Read from the bloc, not from the MyDataModel singleton: `game_available`
/// flips mid-session — joining an agency is the documented way to unlock games —
/// and the singleton was not being refreshed with it. That produced a state
/// where a games button appeared (its builder watched the bloc) and then
/// refused the tap with "games are not available for you" (the handler read
/// the singleton). One value, one source, for both.
///
/// The singleton stays as the fallback for the window before the first fetch
/// lands. Default behavior with every games-setting unset is still "available",
/// because the server returns `game_available = true` in that case.
abstract final class GamesAccess {
  const GamesAccess._();

  /// The live `game_available` from the profile feature's user-data bloc.
  /// Installed by `ProfileModule.registerDependencies`, which runs inside
  /// `DependencyInjectionService.init()` before `runApp` — so it is set before
  /// any screen can ask. Unset (no profile feature) falls through to the
  /// singleton.
  static bool? Function()? liveFlag;

  /// Whether the current user may see and open the games entry points.
  static bool get canPlay =>
      allowed(liveFlag?.call() ?? MyDataModel.getInstance().extras.flag('game_available'));

  /// The one decision every UTD Games entry point shares: the panel's master
  /// switch (`is_games_active`)
  /// AND the per-user `game_available`. With the switch off the API answers
  /// 403, so the entries (list, FAB, nav tab) are hidden instead.
  /// Entries only: a game already open is left to finish. The light chat
  /// games (dice / rock-paper-scissors / lucky number) never go through here.
  static bool allowed(bool? userGameAvailable) =>
      panelSwitchOn() && (userGameAvailable ?? false);

  /// The panel's master switch of the games; the games feature gives its reader, and the games feature owns the entries, so the default is on.
  static bool Function() panelSwitchOn = () => true;
}
