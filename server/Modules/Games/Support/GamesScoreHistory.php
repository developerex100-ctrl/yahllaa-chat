<?php

declare(strict_types=1);

namespace Modules\Games\Support;

use Modules\Ranking\Ports\ScoreHistory;
use Carbon\Carbon;
use Carbon\CarbonInterface;
use Illuminate\Support\Facades\DB;

/**
 * What the games feature tells the ranking about the past: the coins each user WON (coin_game_users.type = 1), the same value the live
 * RankingFeed::gamePlayed adds on every win.
 *
 * A window that opens at midnight (the day, week and month builds) takes its full past days from coin_game_users_daily_aggregated (one
 * row per user/game/day; total_win is exactly SUM(coins) WHERE type = 1, verified bit-equal against the raw tables) up to its REAL
 * coverage (MAX(date), not "yesterday": the aggregate cron runs at 07:00, so for a few hours it lags one day), and only the uncovered
 * tail is summed from the raw live + archive rows. Scanning the raw archive for a month took ~19 s; this takes milliseconds. Every
 * other window (the hour, the few minutes after a watermark) is short and is summed from the raw rows.
 */
final class GamesScoreHistory implements ScoreHistory
{
    public function sections(): array
    {
        return ['games'];
    }

    public function scores(string $section, CarbonInterface $from, ?CarbonInterface $to, bool $fromExclusive = false): array
    {
        if ($section !== 'games') {
            return [];
        }

        $merged = [];
        $rawFrom = $from;
        $rawFromExclusive = $fromExclusive;

        $aligned = ! $fromExclusive && $from->format('H:i:s') === '00:00:00';
        $maxAgg = $aligned ? DB::table('coin_game_users_daily_aggregated')->max('date') : null;

        if ($maxAgg !== null) {
            // the last day the aggregate may answer for: covered by it, and over before the window closes
            $lastDay = Carbon::parse($maxAgg)->startOfDay();
            if ($to !== null) {
                $dayBeforeTo = Carbon::instance($to)->subDay()->startOfDay();
                $lastDay = $lastDay->min($dayBeforeTo);
            }

            $firstDay = Carbon::instance($from)->startOfDay();
            if ($lastDay->gte($firstDay)) {
                $rows = DB::table('coin_game_users_daily_aggregated')
                    ->select('user_id', DB::raw('SUM(total_win) as total'))
                    ->whereBetween('date', [$firstDay->toDateString(), $lastDay->toDateString()])
                    ->whereNotNull('user_id')
                    ->where('user_id', '!=', 0)
                    ->groupBy('user_id')
                    ->get();
                foreach ($rows as $row) {
                    $merged[$row->user_id] = ($merged[$row->user_id] ?? 0) + (int) $row->total;
                }

                $rawFrom = $lastDay->copy()->addDay()->startOfDay();
                $rawFromExclusive = false;
            }
        }

        foreach (['coin_game_users', 'coin_game_users_archive'] as $table) {
            $query = DB::table($table)
                ->select('user_id', DB::raw('SUM(coins) as total'))
                ->where('type', 1)
                ->where('created_at', $rawFromExclusive ? '>' : '>=', $rawFrom->format('Y-m-d H:i:s'))
                ->whereNotNull('user_id')
                ->where('user_id', '!=', 0);
            if ($to !== null) {
                $query->where('created_at', '<=', $to->format('Y-m-d H:i:s'));
            }
            foreach ($query->groupBy('user_id')->get() as $row) {
                $merged[$row->user_id] = ($merged[$row->user_id] ?? 0) + (int) $row->total;
            }
        }

        return array_map('floatval', $merged);
    }
}
