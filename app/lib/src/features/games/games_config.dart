import 'package:general/src/components/payload_flag/payload_flag.dart';

/// The panel's master switch of the games (app-check `is_games_active`): on until the server says off. With it off the games
/// API answers 403, so every entry to the games is hidden.
final PayloadFlag gamesSwitch = PayloadFlag('is_games_active', 'is_games_active', defaultValue: true);
