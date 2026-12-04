<?php

namespace Modules\Ranking\Tests\Feature;

use App\Support\Boundaries;
use Carbon\Carbon;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Redis;
use Modules\Ranking\Services\RankingScoreService;
use Tests\Feature\Regression\RegressionTestCase;

/**
 * One time for everything (owner, 12-03): the ranking's day, week and month are the ones App\Support\Boundaries gives the agencies' target and the host level,
 * on a Sunday-week server and on a server whose old week was Saturday (week_cutover), and whatever zone APP_TIMEZONE names.
 */
final class RankingWeekIsTheBoundariesWeekTest extends RegressionTestCase
{
    private string $zone0 = 'UTC';

    protected function setUp(): void
    {
        parent::setUp();
        $this->zone0 = date_default_timezone_get();
    }

    protected function tearDown(): void
    {
        date_default_timezone_set($this->zone0);
        Carbon::setTestNow();
        Boundaries::flush();
        parent::tearDown();
    }

    private function plantCutover(?array $plan): void
    {
        DB::table('settings')->where('key', Boundaries::CUTOVER_KEY)->delete();
        if ($plan !== null) {
            DB::table('settings')->insert(['key' => Boundaries::CUTOVER_KEY, 'value' => json_encode($plan), 'created_at' => now(), 'updated_at' => now()]);
        }
        Cache::flush();
        Boundaries::flush();
    }

    private function fmt(array $window): array
    {
        return [$window[0]->copy()->utc()->format('Y-m-d H:i:s.u'), $window[1]->copy()->utc()->format('Y-m-d H:i:s.u')];
    }

    /** @return array<string,array{0:string,1:string,2:string}> */
    public static function moments(): array
    {
        $out = [];
        foreach (['UTC', 'Asia/Dubai', 'America/New_York'] as $zone) {
            foreach (['2026-11-21 00:00:00', '2026-11-25 12:00:00', '2026-11-27 23:59:59', '2026-11-28 00:00:00', '2026-11-29 00:00:00', '2026-12-02 12:00:00', '2026-12-05 23:59:59', '2026-12-06 00:00:00', '2026-12-31 23:59:59'] as $utc) {
                foreach (['none', 'saturday'] as $plan) {
                    $out["{$zone} {$utc} {$plan}"] = [$zone, $utc, $plan];
                }
            }
        }

        return $out;
    }

    #[\PHPUnit\Framework\Attributes\DataProvider('moments')]
    public function test_the_ranking_windows_are_the_boundaries_windows(string $zone, string $utc, string $plan): void
    {
        config(['app.timezone' => $zone]);
        date_default_timezone_set($zone);
        $this->plantCutover($plan === 'saturday' ? Boundaries::cutoverFrom(Carbon::parse('2026-11-21', 'UTC'), Carbon::parse('2026-11-27', 'UTC')) : null);
        $at = Carbon::parse($utc, 'UTC')->setTimezone($zone);
        Carbon::setTestNow($at);
        $scores = app(RankingScoreService::class);

        foreach (['weekly' => 'week', 'monthly' => 'month', 'daily' => 'day'] as $period => $unit) {
            $this->assertSame($this->fmt(Boundaries::window($unit, $at)), $this->fmt($scores->periodWindow($period)), "{$period} at {$utc} UTC, app zone {$zone}, plan {$plan}");
        }
        $this->assertSame($this->fmt(Boundaries::window('week', $at)), $this->fmt($scores->weekWindowAt($at->copy())), 'weekWindowAt');
    }

    public function test_the_week_starts_on_sunday_00_gmt_on_a_server_that_is_not_in_gmt(): void
    {
        config(['app.timezone' => 'Asia/Dubai']);
        date_default_timezone_set('Asia/Dubai');
        $this->plantCutover(null);
        Carbon::setTestNow(Carbon::parse('2026-11-25 12:00:00', 'UTC')->setTimezone('Asia/Dubai')); // a Wednesday

        [$start, $end] = app(RankingScoreService::class)->periodWindow('weekly');

        $this->assertSame(['2026-11-22 00:00:00', '2026-11-28 23:59:59'], [$start->copy()->utc()->format('Y-m-d H:i:s'), $end->copy()->utc()->format('Y-m-d H:i:s')]);
    }

    /**
     * Nuo (decision 12-03): a server whose stored week_start is saturday and that has NO week_cutover (it already counts Sunday weeks: its boards are keyed
     * by the Sunday 11-29 and no weekly prize was paid) gets the plain Sunday week, with no special cut in the ranking, and the old Saturday keys are never read.
     */
    public function test_a_saturday_week_start_without_a_cutover_counts_plain_sunday_weeks_and_never_reads_the_old_saturday_keys(): void
    {
        DB::table('settings')->updateOrInsert(['key' => 'week_start'], ['value' => 'saturday', 'created_at' => now(), 'updated_at' => now()]);
        $this->plantCutover(null);
        $scores = app(RankingScoreService::class);

        foreach (['2026-11-29 00:00:00' => '2026-11-29', '2026-12-01 12:00:00' => '2026-11-29', '2026-12-05 23:59:59' => '2026-11-29', '2026-12-06 00:00:00' => '2026-12-06'] as $at => $token) {
            Carbon::setTestNow(Carbon::parse($at, 'UTC'));
            $this->assertSame($token, $scores->bucketToken('weekly'), $at);
            $this->assertSame("rank:wealth:weekly:{$token}", $scores->bucketKey('wealth', 'weekly'), $at);
        }

        Carbon::setTestNow(Carbon::parse('2026-12-01 12:00:00', 'UTC'));
        [$start, $end] = $scores->periodWindow('weekly');
        $this->assertSame(['2026-11-29 00:00:00.000000', '2026-12-05 23:59:59.999999'], [$start->format('Y-m-d H:i:s.u'), $end->format('Y-m-d H:i:s.u')], 'no cut at the Saturday');

        // the read touches the Sunday key only: a key of the old Saturday weeks (11-21, 11-28) is not asked for
        Redis::shouldReceive('zcard')->once()->with('rank:wealth:weekly:2026-11-29')->andReturn(0);
        $this->assertSame([], $scores->topN('wealth', 'weekly', 10));
    }
}
