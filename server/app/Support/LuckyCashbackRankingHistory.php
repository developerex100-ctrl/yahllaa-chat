<?php

declare(strict_types=1);

namespace App\Support;

use Carbon\CarbonInterface;
use Illuminate\Support\Facades\DB;
use Modules\Ranking\Ports\ScoreHistory;

/**
 * The `lucky` board's producer for the LuckyCashback box (the module installed in place of the old lucky gifts).
 *
 * The module keeps every round in `f_lucky_cashback__rounds` and reports nothing to the ranking, so the lucky board had no
 * producer at all and read as empty ("NO Data", "My total: 0").
 *
 * The points are 5% of what the sender spent: a 10.000 send counts 500 into the board (owner's rule, 2026-12-10). `cost` is
 * already price x quantity, so the quantity is never counted again, and the share is rounded to whole coins so the board
 * never shows a fraction.
 *
 * Only served while the module's table exists (SchemaProbe): a base without the module answers nothing and its board stays
 * exactly as empty as before.
 */
final class LuckyCashbackRankingHistory implements ScoreHistory
{
    private const TABLE = 'f_lucky_cashback__rounds';

    private const SECTION = 'lucky';

    /** how much of a send counts into the board: 5% (10.000 sent -> 500 points) */
    private const RATE = 0.05;

    public function sections(): array
    {
        return SchemaProbe::hasTable(self::TABLE) ? [self::SECTION] : [];
    }

    public function scores(string $section, CarbonInterface $from, ?CarbonInterface $to, bool $fromExclusive = false): array
    {
        if ($section !== self::SECTION || ! SchemaProbe::hasTable(self::TABLE)) {
            return [];
        }

        $query = DB::table(self::TABLE)
            ->select('sender_id as member', DB::raw('SUM(cost) as score'))
            ->whereNotNull('sender_id')
            ->where('sender_id', '!=', 0)
            ->where('cost', '>', 0)
            ->where('created_at', $fromExclusive ? '>' : '>=', $from->format('Y-m-d H:i:s'));

        if ($to !== null) {
            $query->where('created_at', '<=', $to->format('Y-m-d H:i:s'));
        }

        return $query->groupBy('sender_id')->pluck('score', 'member')
            ->map(static fn ($cost): float => (float) round((float) $cost * self::RATE))
            ->all();
    }
}
