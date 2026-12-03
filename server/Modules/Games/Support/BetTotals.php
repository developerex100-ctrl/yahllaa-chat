<?php

namespace Modules\Games\Support;

use Carbon\CarbonInterface;
use Illuminate\Support\Facades\DB;

/**
 * The coins a user BET in the games over a window (rounds of type 0 in coin_game_users; wins are type 1 and never count), for the
 * features that ask by name: games.bet_total and games.bettors_over (the Game welfare event, 2026-11-23).
 *
 * The window is read from today's table and the archive in ONE statement: coin_game:archive moves yesterday (UTC) to
 * coin_game_users_archive at 07:00, and a day in another time zone (UTC+3) spans two UTC days, so part of a window may already be
 * archived and the rest not. The archive moves a day inside one transaction, and one statement reads one snapshot, so no row is
 * counted twice or missed while it moves. The two tables are read directly (each on its (user_id, created_at) / (created_at) index)
 * instead of through the coin_game_users_all view, whose UNION the optimizer may not filter before it builds it.
 *
 * Bounds: $from inclusive, $to exclusive, any time zone (converted to the app's, the one created_at is written in).
 */
final class BetTotals
{
    public const BET = 0;

    /** a user's page reads one index range; the bettors' page groups a whole window, run off-peak by its caller */
    private const USER_TIMEOUT_MS = 5000;
    private const PAGE_TIMEOUT_MS = 60000;

    public function forUser(int $userId, CarbonInterface $from, CarbonInterface $to): int
    {
        [$a, $b] = $this->bounds($from, $to);
        $part = 'select coins from %s where user_id = ? and type = ? and created_at >= ? and created_at < ?';
        $row = DB::selectOne(
            $this->bounded('coalesce(sum(t.coins), 0) as total from ('
                . sprintf($part, 'coin_game_users') . ' union all ' . sprintf($part, 'coin_game_users_archive') . ') t', self::USER_TIMEOUT_MS),
            [$userId, self::BET, $a, $b, $userId, self::BET, $a, $b]
        );

        return (int) ($row->total ?? 0);
    }

    /**
     * The users whose bets in the window reach $min, by id after $afterUserId, at most $limit of them: [userId => total], in id order.
     * The caller pages by passing the last id it got.
     *
     * @return array<int, int>
     */
    public function usersOver(CarbonInterface $from, CarbonInterface $to, int $min, int $afterUserId, int $limit): array
    {
        if ($limit <= 0) {
            return [];
        }
        [$a, $b] = $this->bounds($from, $to);
        $part = 'select user_id, coins from %s where type = ? and created_at >= ? and created_at < ? and user_id > ?';
        $rows = DB::select(
            $this->bounded('t.user_id, sum(t.coins) as total from ('
                . sprintf($part, 'coin_game_users') . ' union all ' . sprintf($part, 'coin_game_users_archive')
                . ') t group by t.user_id having sum(t.coins) >= ? order by t.user_id limit ?', self::PAGE_TIMEOUT_MS),
            [self::BET, $a, $b, $afterUserId, self::BET, $a, $b, $afterUserId, $min, $limit]
        );

        $out = [];
        foreach ($rows as $row) {
            $out[(int) $row->user_id] = (int) $row->total;
        }

        return $out;
    }

    /** @return array{0: string, 1: string} */
    private function bounds(CarbonInterface $from, CarbonInterface $to): array
    {
        $zone = (string) config('app.timezone', 'UTC');

        return [
            $from->copy()->setTimezone($zone)->format('Y-m-d H:i:s'),
            $to->copy()->setTimezone($zone)->format('Y-m-d H:i:s'),
        ];
    }

    /** a select with a time limit: the optimizer hint on MySQL, SET STATEMENT ... FOR on MariaDB (which ignores the hint); none elsewhere */
    private function bounded(string $selectBody, int $ms): string
    {
        $connection = DB::connection();
        if (! in_array($connection->getDriverName(), ['mysql', 'mariadb'], true)) {
            return 'select ' . $selectBody;
        }
        $connection->reconnectIfMissingConnection();
        $version = (string) $connection->getPdo()->getAttribute(\PDO::ATTR_SERVER_VERSION);

        return stripos($version, 'mariadb') !== false
            ? 'SET STATEMENT max_statement_time=' . ($ms / 1000) . ' FOR select ' . $selectBody
            : 'select /*+ MAX_EXECUTION_TIME(' . $ms . ') */ ' . $selectBody;
    }
}
