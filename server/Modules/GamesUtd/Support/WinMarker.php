<?php

namespace Modules\GamesUtd\Support;

use App\Helpers\Common;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Schema;

/**
 * Describes every win the provider paid (f_games_utd__game_win_marks), so the admin can review the ones that came with no bet before them.
 *
 * The provider's own documentation has wins with no bet of the same round (reward types 3 to 6: the piggy bank, the daily and weekly
 * boards, the beginner task) and make-up-orders for a bet this server never got, so such a win is paid and marked, never refused. The mark
 * is written in the caller's transaction (it leaves with the claim or not at all) inside its own savepoint, and a failure of the mark is
 * logged and swallowed: the balance and the answer to the provider never depend on it.
 */
final class WinMarker
{
    /** The Games Settings number: a win above it is marked "over the limit". Empty or 0 is no limit (the default). */
    public const LIMIT_CONFIG = 'games_utd_unmatched_win_limit';

    public const SOURCE_CHANGE_BALANCE = 'change';

    public const SOURCE_MAKE_UP = 'make_up';

    private static ?bool $hasArchive = null;

    public static function limit(): int
    {
        $raw = Common::getConfig(self::LIMIT_CONFIG);

        return $raw === null || trim((string) $raw) === '' ? 0 : max(0, (int) $raw);
    }

    /** a bet of this player in this round of this game, in today's table or (once the daily archive moved it) in the archive */
    public static function hasBet(int $uid, mixed $gameId, mixed $roundId): bool
    {
        if (DB::table('coin_game_users')->where('user_id', $uid)->where('type', 0)->where('game_id', (string) $gameId)->where('round_id', (string) $roundId)->exists()) {
            return true;
        }

        self::$hasArchive ??= Schema::hasTable('coin_game_users_archive');
        if (! self::$hasArchive) {
            return false;
        }

        // the archive keeps game_id and round_id as text (varchar), so they are compared as text: no cast, '12abc' is not '12' and 'R-12' is a round
        return DB::table('coin_game_users_archive')->where('user_id', $uid)->where('game_id', (string) $gameId)->where('round_id', (string) $roundId)->where('type', 0)->exists();
    }

    public static function record(int $uid, string $orderId, mixed $gameId, mixed $roundId, int $rewardType, int $coins, string $source): void
    {
        try {
            DB::transaction(function () use ($uid, $orderId, $gameId, $roundId, $rewardType, $coins, $source) {
                $limit = self::limit();
                DB::table('f_games_utd__game_win_marks')->insert([
                    'user_id' => $uid,
                    'order_id' => mb_substr($orderId, 0, 191),
                    'game_id' => $gameId === null ? null : mb_substr((string) $gameId, 0, 191),
                    'round_id' => $roundId === null ? null : mb_substr((string) $roundId, 0, 191),
                    'reward_type' => max(0, min(65535, $rewardType)),
                    'coins' => $coins,
                    'source' => $source,
                    'matched' => self::hasBet($uid, $gameId, $roundId),
                    'over_limit' => $limit > 0 && $coins > $limit,
                    'created_at' => now(),
                ]);
            });
        } catch (\Throwable $e) {
            Log::error('GamesUtd win mark failed', \App\Support\FailureForLog::of($e));
        }
    }
}
