<?php

declare(strict_types=1);

namespace Modules\GamesUtd\Support;

/**
 * The virtual world's place on the provider wire. The world server calls the same wallet callbacks a games provider does, with this
 * as the game id: a call with it is a world purchase, not a bet, so it never reaches the games ranking or profit, and it is accepted
 * only with the world's own launch token (WorldLaunchToken), never with a Sanctum token.
 */
final class WorldGame
{
    public const GAME_ID = 'utd_world';

    public static function is(mixed $gameId): bool
    {
        return is_string($gameId) && $gameId === self::GAME_ID;
    }
}
