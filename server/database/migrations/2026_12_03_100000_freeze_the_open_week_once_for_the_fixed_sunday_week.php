<?php

use App\Support\Boundaries;
use App\Support\LegacyWeekSetting;
use Carbon\Carbon;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * The week is Sunday to Saturday for every server (owner, 12-02). A server whose old week started on another day (week_start = saturday on two of ours) has
 * a week OPEN the moment this ships. That week is frozen here, once, by the upgrade itself (not by a command somebody must remember): the setting
 * `week_cutover` (App\Support\Boundaries) says the old week ends on its own old edge and the first new week runs from the next day to the first Saturday that
 * makes it 7 days or more, then Sunday weeks. The ranking, the agencies' target and the host level read that one setting, so none of them can start
 * the week on another day than the others.
 *
 * Idempotent: a `week_cutover` that is there is never touched (settings.key has no unique index, so it is looked up, not insertOrIgnore'd). Nothing is
 * written when the old week was Sunday, when no old week is stored anywhere (nothing to carry), or when the old week already ended. A freeze the old commands
 * made (target_week_open_start + target_week_cutover, ranking_legacy_week) is honoured while its week is still open, so no week is carried twice.
 * week_start / week_end are not read by anything that counts a day any more and are left where they are (retired by RetireWeekSettings, with their backup).
 *
 * NO STORED WEEK MEANS SUNDAY, so nothing is written (owner decision 12-03). Before the Start of week screen was removed (11-26, #1314) the code answered
 * differently when the row was absent, and this is the reference of what each reader did:
 *
 *   reader                                   week_start absent
 *   Ranking  (RankingScoreService)           Monday  (`?? Carbon::MONDAY`)
 *   HostLevel (HostLevelTrait)               Monday  (`startOfWeek()` with no argument)
 *   Agencies' target (TimeHelper)            Sunday  (`?? 'SUNDAY'`)
 *   LegacyWeekSetting (the one-off freezes)  Monday  (the default of find('week_start', 'MONDAY'), source 'default')
 *
 * Sunday wins because the target is the one that pays a host by the week (a Monday week would give its first new week 13 days), because the ranking's
 * own seeder planted `week_start = sunday` on every server that has the ranking (so no such server lacks the row), and because the only server read
 * without a row (LikLok staging) is a fresh install made after the screen went: it has no open old week. A fresh install is therefore Sunday weeks from
 * the first day.
 *
 * Nothing is written either when the agencies' target already closed a weekly window that starts on or after the old week's first day
 * (target_earning_window_closes): that server has already crossed into Sunday weeks (its ranking boards are keyed by them too), and a cutover written now would
 * split the week its people are looking at.
 *
 * down() takes the row out (it is a plan this migration made, not a choice of the customer).
 */
return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('settings') || DB::table('settings')->where('key', Boundaries::CUTOVER_KEY)->exists()) {
            return;
        }

        $plan = $this->plan(Carbon::now('UTC'));
        if ($plan === null || $this->alreadyCountsSundayWeeks($plan['old_start'])) {
            return;
        }

        DB::table('settings')->insert([
            'key' => Boundaries::CUTOVER_KEY,
            'value' => json_encode($plan),
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        Boundaries::flush();
    }

    public function down(): void
    {
        if (! Schema::hasTable('settings')) {
            return;
        }

        DB::table('settings')->where('key', Boundaries::CUTOVER_KEY)->delete();
        Boundaries::flush();
    }

    private function alreadyCountsSundayWeeks(string $oldStart): bool
    {
        return Schema::hasTable('target_earning_window_closes')
            && DB::table('target_earning_window_closes')->where('period_type', 'weekly')->where('status', 'closed')->where('window_start', '>=', $oldStart)->exists();
    }

    /** @return array{old_start:string,old_end:string,first_start:string,first_end:string}|null */
    private function plan(Carbon $now): ?array
    {
        $today = $now->format('Y-m-d');
        $value = fn (string $key): ?string => ($v = DB::table('settings')->where('key', $key)->value('value')) === null || trim((string) $v) === '' ? null : trim((string) $v);
        $isDate = fn (?string $v): bool => $v !== null && preg_match('/^\d{4}-\d{2}-\d{2}$/D', $v) === 1;

        // a freeze the old commands made: its week is still open only when the Sunday weeks have not started yet
        $open = $value('target_week_open_start');
        $cutover = $value('target_week_cutover');
        if ($isDate($open) && $isDate($cutover)) {
            return $cutover > $today
                ? Boundaries::cutoverFrom(Carbon::parse($open, 'UTC'), Carbon::parse($cutover, 'UTC')->subDay())
                : null;
        }
        $ranking = $value('ranking_legacy_week');
        if ($ranking !== null && is_array($data = json_decode($ranking, true)) && isset($data['start'], $data['end'])) {
            $end = Carbon::parse($data['end'], 'UTC');

            return $end->format('Y-m-d') >= $today ? Boundaries::cutoverFrom(Carbon::parse($data['start'], 'UTC'), $end) : null;
        }

        $old = LegacyWeekSetting::read();
        if ($old['source'] === 'default' || ! defined(Carbon::class . '::' . $old['start'])) {
            return null;
        }

        return Boundaries::planCutover($now, (int) constant(Carbon::class . '::' . $old['start']));
    }
};
