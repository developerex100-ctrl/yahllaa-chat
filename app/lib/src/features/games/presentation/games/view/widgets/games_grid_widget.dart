import 'package:general/src/features/games/domain/game_entity.dart';
import 'package:general/src/features/games/games.dart';
import 'package:general/src/core/base/places.dart';
import 'game_card_item.dart';

/// Renders the "outer" games grid and centralizes the open-game flow
/// (OpenGameBloc + Leader CC web-view routing).
///
/// The games page draws it; the launch logic lives here, in exactly one place. Visibility is gated server-side via
/// [GamesAccess.canPlay] (`game_available`), never recomputed on the client.
class GamesGridWidget extends StatelessWidget {
  const GamesGridWidget({
    super.key,
    required this.bloc,
    this.shrinkWrap = false,
    this.physics,
    this.maxItems,
  });

  final ExploreBloc bloc;
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  /// Caps the number of cards rendered (a compact preview).
  /// Null shows the full list.
  final int? maxItems;

  /// [mini]: the game is opened over another screen, so it plays in the mini sheet and that screen stays in sight, unless the panel set
  /// the game to full screen. The games page opens it on a page of its own.
  static void openGame(BuildContext context, GameDataEntity game, {bool mini = false}) {
    final inSheet = mini && !game.playsFullScreen;
    final miniUrl = game.miniUrl ?? '';
    Places.call('games.launch', {
      'context': context,
      'url': inSheet && miniUrl.isNotEmpty ? miniUrl : game.url ?? '',
      'gameId': game.id ?? -1,
      'mini': inSheet,
    });
  }

  @override
  Widget build(BuildContext context) {
    // Opening a game is the UTD Games add-on's job: without it there is nothing to launch, so no game is drawn.
    if (Places.entries('games.launch').isEmpty) return const SizedBox.shrink();
    final List<GameDataEntity> games = [
      ...bloc.state.catalogue?.fullGames ?? [],
    ];

    final int itemCount = maxItems != null && games.length > maxItems!
        ? maxItems!
        : games.length;

    return GridView.builder(
      itemCount: itemCount,
      shrinkWrap: shrinkWrap,
      physics: physics,
      padding: context.paddingZero(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 5,
      ),
      itemBuilder: (context, index) {
        final game = games[index];
        return InkWell(
          onTap: () => openGame(context, game),
          child: GameCardItem(
            title: game.name ?? '',
            img: game.image ?? '',
          ),
        );
      },
    );
  }
}
