import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/games/games_access.dart';
import 'package:general/src/features/games/presentation/home_actions/games_home_action.dart';
import 'package:general/src/features/games/games_routes.dart';
import 'package:general/src/features/games/games_strings.dart';

/// Id of the games row in the profile menu.
const String gamesMenuEntryId = 'games';

/// The games row of the "Me" menu: it opens the games page (the catalogue; a tap on a game launches it). Shown only
/// while the games are open for this user (the panel switch and `game_available`).
final ProfileMenuEntry gamesMenuEntry = ProfileMenuEntry(
  id: gamesMenuEntryId,
  order: 60,
  feature: 'games',
  titleKey: GamesStrings.games,
  iconKey: 'games.menu.icon',
  iconBuilder: (_) => const GamesIcon(size: 30),
  onTap: (context) => Navigator.pushNamed(context, GamesRoutes.gamesPage),
  visible: (_) => GamesAccess.canPlay,
);
