<?php

namespace Modules\Games\Console;

use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Modules\Games\Services\GamesVisibility;
use Modules\Games\Support\UnlockConditions;

/**
 * One-off: opens the games for good for every user who meets a registered condition today (the rule opens them for a user the first time he
 * meets one, and the users who met one before the rule shipped have not been asked yet). Run it once after the features that register
 * conditions are installed; running it again opens nothing that is already open.
 */
class BackfillGamesUnlocks extends Command
{
    protected $signature = 'games:unlock-backfill {--dry-run : count who would be opened, write nothing} {--chunk=1000}';

    protected $description = 'Open the games for good for every user who meets a registered unlock condition today (one-off)';

    public function handle(GamesVisibility $visibility): int
    {
        if (UnlockConditions::all() === []) {
            $this->warn('No feature has registered an unlock condition: nothing to open.');

            return self::SUCCESS;
        }

        $dry = (bool) $this->option('dry-run');
        $opened = 0;
        DB::table('users')
            ->leftJoin('f_games__unlocks', 'f_games__unlocks.user_id', '=', 'users.id')
            ->whereNull('f_games__unlocks.id')
            ->select('users.id')
            // by id, not by offset: the rows this loop writes leave the whereNull set, and an offset chunk would skip the ones that slide into its place
            ->chunkById(max(1, (int) $this->option('chunk')), function ($rows) use ($visibility, $dry, &$opened) {
                foreach ($rows as $row) {
                    $met = UnlockConditions::firstMet((int) $row->id);
                    if ($met === null) {
                        continue;
                    }
                    $opened++;
                    if (! $dry) {
                        $visibility->unlock((int) $row->id, $met);
                    }
                }
            }, 'users.id', 'id');

        $this->info(($dry ? 'would open ' : 'opened ') . $opened . ' user(s)');

        return self::SUCCESS;
    }
}
