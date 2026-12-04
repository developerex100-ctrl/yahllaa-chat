<?php

namespace Modules\Ranking\Tests\Feature;

use App\Models\Setting;
use Carbon\Carbon;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use App\Support\Boundaries;
use Carbon\CarbonInterface;
use Modules\Ranking\Services\RankingScoreService;
use Tests\Feature\Regression\RegressionTestCase;

/**
 * The ranking week is Sunday to Saturday, fixed (owner decision 2026-11-26): no setting, and no Carbon global, moves it. The week that is open when
 * this ships keeps its old bounds (Boundaries' week_cutover, written by the upgrade) and the first new week carries the days after it up to the first Saturday.
 */
final class RankingFixedSundayWeekTest extends RegressionTestCase
{
    /** a server whose week started on Saturday (Nuo): the open week is Sat 11-21 .. Fri 11-27 */
    private const SATURDAY_START = ['start' => '2026-11-21 00:00:00.000000', 'end' => '2026-11-27 23:59:59.999999'];

    protected function setUp(): void
    {
        parent::setUp();
        // a weekly prize book of the add-on, if it is on, must not answer these: the tests tell the ledger what they want (rolled back with the test)
        if (\Illuminate\Support\Facades\Schema::hasTable('ranking_types')) {
            DB::table('ranking_types')->where('schedule', 'weekly')->update(['schedule' => 'daily']);
        }
    }

    protected function tearDown(): void
    {
        Carbon::setTestNow();
        Boundaries::flush();
        Setting::flushEventListeners();
        parent::tearDown();
    }

    private function scores(): RankingScoreService
    {
        return app(RankingScoreService::class);
    }

    private function setRow(string $key, ?string $value): void
    {
        DB::table('settings')->updateOrInsert(['key' => $key], ['value' => $value, 'created_at' => now(), 'updated_at' => now()]);
        Cache::flush();
    }

    private function fmt(Carbon $c): string
    {
        return $c->format('Y-m-d H:i:s.u');
    }

    /** @return array{0: string, 1: string} */
    private function pair(array $window): array
    {
        return [$window[0]->toDateString(), $this->fmt($window[1])];
    }

    public function test_the_weekly_window_is_sunday_to_saturday_whatever_the_old_settings_or_carbon_say(): void
    {
        foreach (['monday', 'saturday', 'friday', null] as $old) {
            $this->setRow('week_start', $old);
            Carbon::setTestNow('2026-11-25 12:00:00'); // a Wednesday

            [$start, $end] = $this->scores()->periodWindow('weekly');

            $this->assertSame('2026-11-22 00:00:00.000000', $this->fmt($start), (string) $old);
            $this->assertSame('2026-11-28 23:59:59.999999', $this->fmt($end), (string) $old);
            $this->assertSame('2026-11-22', $this->scores()->bucketToken('weekly'), (string) $old);
            $this->assertSame(Carbon::SUNDAY, $this->scores()->weekStartDay());
        }
    }

    public function test_a_removed_setting_does_not_make_the_week_monday(): void
    {
        DB::table('settings')->whereIn('key', ['week_start', 'week_end'])->delete();
        Cache::flush();
        Carbon::setTestNow('2026-11-25 12:00:00');

        $this->assertSame(Carbon::SUNDAY, $this->scores()->weekStartDay());
        $this->assertSame('2026-11-22', $this->scores()->periodWindow('weekly')[0]->toDateString());
    }

    /** the plan the upgrade writes for the Saturday-start server: the old week 11-21..11-27, the first new week 11-28..12-05 (8 days) */
    private function plantSaturdayCutover(): void
    {
        $this->setRow(Boundaries::CUTOVER_KEY, json_encode(Boundaries::cutoverFrom(Carbon::parse('2026-11-21', 'UTC'), Carbon::parse('2026-11-27', 'UTC'))));
        Boundaries::flush();
    }

    public function test_a_saturday_start_week_closes_on_friday_and_the_first_new_week_carries_the_saturday_to_the_next_saturday(): void
    {
        $this->plantSaturdayCutover();

        Carbon::setTestNow('2026-11-25 12:00:00');
        [$start, $end] = $this->scores()->periodWindow('weekly');
        $this->assertSame(['2026-11-21', '2026-11-27 23:59:59.999999'], [$start->toDateString(), $this->fmt($end)], 'the open week keeps its bounds');
        $this->assertSame('2026-11-21', $this->scores()->bucketToken('weekly'), 'the live bucket keeps its key');

        $previousEnd = $end;
        foreach (['2026-11-28 12:00:00' => ['2026-11-28', '2026-12-05 23:59:59.999999'], '2026-12-02 12:00:00' => ['2026-11-28', '2026-12-05 23:59:59.999999'], '2026-12-06 00:00:00' => ['2026-12-06', '2026-12-12 23:59:59.999999']] as $at => [$wantStart, $wantEnd]) {
            Carbon::setTestNow($at);
            [$start, $end] = $this->scores()->periodWindow('weekly');
            $this->assertSame([$wantStart, $wantEnd], [$start->toDateString(), $this->fmt($end)], $at);
            if ($end != $previousEnd) {
                $this->assertSame($previousEnd->copy()->addMicrosecond()->toDateString(), $start->toDateString(), 'no gap and no overlap');
            }
            $previousEnd = $end;
        }
    }

    public function test_the_payout_days_of_a_saturday_start_server_are_the_saturday_and_the_first_sunday_after_the_long_week(): void
    {
        $this->plantSaturdayCutover();

        Carbon::setTestNow('2026-11-28 00:00:10');
        $this->assertSame(['2026-11-21', '2026-11-27 23:59:59.999999'], $this->pair($this->scores()->previousWeekWindow()), 'Saturday pays the week that closed on Friday');

        Carbon::setTestNow('2026-12-06 00:00:10');
        $this->assertSame(['2026-11-28', '2026-12-05 23:59:59.999999'], $this->pair($this->scores()->previousWeekWindow()), 'the first new week (8 days) is paid when it ends');

        Carbon::setTestNow('2026-12-13 00:00:10');
        $this->assertSame(['2026-12-06', '2026-12-12 23:59:59.999999'], $this->pair($this->scores()->previousWeekWindow()), 'then plain Sunday weeks');

        Carbon::setTestNow('2026-12-02 00:00:10');
    }
}
