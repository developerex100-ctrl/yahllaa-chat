<?php

declare(strict_types=1);

namespace Modules\GamesUtd\Support;

use Illuminate\Support\Facades\DB;

/**
 * The token the world game proves the player with. 32 random bytes; only the sha256 of it is stored, so a copy of the table is no key. It is
 * the player's own, short-lived, replaced at every entry (the old one stops working the moment a new one is issued), and checked against the
 * database every time: no cache, so a removed token never works for a minute more. It is not a Sanctum token and opens no route of the API; the
 * only reader is the wallet callbacks' middleware, for the world's game id.
 */
final class WorldLaunchToken
{
    public const MINUTES = 10;

    /** @return string the plain token: shown once, to the app that asked */
    public static function issue(int $userId, int $minutes = self::MINUTES): string
    {
        $plain = bin2hex(random_bytes(32));

        DB::transaction(function () use ($userId, $plain, $minutes) {
            DB::table('f_games_utd__world_launch_tokens')->where('user_id', $userId)->delete();
            DB::table('f_games_utd__world_launch_tokens')->insert([
                'user_id' => $userId,
                'token_hash' => self::hash($plain),
                'expires_at' => now()->addMinutes(max(1, $minutes)),
                'created_at' => now(),
            ]);
        });

        return $plain;
    }

    /**
     * Whether [$plain] is the live token of player [$userId]. With [$ignoreExpiry] an expired one that still exists counts (a retry of an
     * order this player already paid: the answer moves nothing); a replaced or unknown token never counts.
     */
    public static function valid(string $plain, int $userId, bool $ignoreExpiry = false): bool
    {
        if ($plain === '' || ! ctype_xdigit($plain) || strlen($plain) !== 64) {
            return false;
        }

        $q = DB::table('f_games_utd__world_launch_tokens')->where('token_hash', self::hash($plain))->where('user_id', $userId);
        if (! $ignoreExpiry) {
            $q->where('expires_at', '>', now());
        }

        return $q->exists();
    }

    public static function hash(string $plain): string
    {
        return hash('sha256', $plain);
    }
}
