import 'package:general/src/core/index.dart';

class GamesEntity extends Equatable {
  final List<GameDataEntity>? fullGames;

  const GamesEntity({
    this.fullGames,
  });

  @override
  List<Object?> get props => [fullGames];
}

class GameDataEntity extends Equatable {
  final int? id;
  final String? name;
  final String? image;
  final String? url;

  /// The link the game plays from in the mini sheet: the one the panel's screen mode picks (the half or the HD half link). Empty when the
  /// server sends none (a server before it sent this field): the game then plays [url] in the sheet.
  final String? miniUrl;
  final bool? isStatic;
  final int? highSafety;
  final double? high;
  final int? screenMode;
  final int? isHot;
  final int? type;

  /// The panel's screen mode that plays a game on a full page wherever it is opened (the provider asks for it); 0 (half) and 2 (HD half)
  /// play in the mini sheet when the game is opened over another screen.
  static const int fullScreenMode = 1;

  bool get playsFullScreen => screenMode == fullScreenMode;

  const GameDataEntity({
    this.id,
    this.name,
    this.image,
    this.url,
    this.miniUrl,
    this.highSafety,
    this.high,
    this.screenMode,
    this.isHot,
    this.isStatic = false,
    this.type,
  });

  @override
  List<Object?> get props => [
        id,
        name,
        image,
        url,
        miniUrl,
        isStatic,
        highSafety,
        high,
        screenMode,
        type,
      ];
}
