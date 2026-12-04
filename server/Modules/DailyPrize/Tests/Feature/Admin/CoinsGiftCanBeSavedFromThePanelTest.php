<?php

declare(strict_types=1);

namespace Modules\DailyPrize\Tests\Feature\Admin;

use App\Models\Admin;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Modules\DailyPrize\Entities\DailyGift;
use Modules\DailyPrize\Tests\Support\RequiresFeatures;
use Tests\Concerns\ProvisionsAdminRbac;
use Tests\Support\FillsRows;
use Tests\TestCase;

/**
 * XD report 43 (the same fault as the task rewards): a coins gift could not be saved from the panel. The days box stays in the page (hidden) for a
 * type without days and its count input is `required`: a browser sends nothing and says nothing while a hidden control is invalid.
 */
final class CoinsGiftCanBeSavedFromThePanelTest extends TestCase
{
    use ProvisionsAdminRbac, DatabaseTransactions, FillsRows, RequiresFeatures;

    protected function setUp(): void
    {
        parent::setUp();
        if (DB::connection()->getDriverName() !== 'mysql') {
            $this->markTestSkipped('The admin screens need the MySQL schema.');
        }
        $this->requireFeatures('Vip', 'Mall');
        Cache::flush();
        DB::table('app_features')->whereIn('slug', ['mall', 'vip'])->update(['status' => 1]);
        foreach (['mall', 'vip'] as $slug) {
            \App\Services\AppFeatureService::forgetStatus($slug);
        }
        DB::table('admin_users')->where('id', 1)->delete();
        $id = (int) DB::table('admin_users')->insertGetId([
            'email' => 'qa-703-' . uniqid(), 'password' => bcrypt('x'), 'name' => 'QA 703', 'type' => 'employee',
            ...(\Illuminate\Support\Facades\Schema::hasColumn('admin_users', 'country_id') ? ['country_id' => 0] : []),
            'created_at' => now(), 'updated_at' => now(),
        ]);
        DB::table('admin_role_users')->insertOrIgnore(['role_id' => $this->adminRoleId('administrator'), 'user_id' => $id, 'created_at' => now(), 'updated_at' => now()]);
        $this->actingAs(Admin::findOrFail($id), 'admin');
    }

    private function week(): int
    {
        return 90 + random_int(1, 9); // a week no real row uses
    }

    public function test_the_create_screen_asks_for_the_days_only_while_the_days_box_is_on_screen(): void
    {
        $week = $this->week();

        $response = $this->get("/admin/daily-gifts/{$week}/create");
        if ($response->isRedirection()) {
            $response = $this->get($response->headers->get('Location'));
        }
        $html = $response->assertOk()->getContent();

        $this->assertStringContainsString('class="pnl-input duration-count"', $html);
        $this->assertStringContainsString('input.required = input.offsetParent !== null', $html, 'the hidden days box would block a coins gift with no message');
    }

    public function test_a_coins_gift_is_saved_with_the_days_box_empty_as_the_browser_posts_it(): void
    {
        $week = $this->week();

        $this->post("/admin/daily-gifts/{$week}", ['order' => 1, 'gift_type' => 'coins', 'target3' => 100, 'expire' => '']);

        $row = DailyGift::where('type', $week)->first();
        $this->assertNotNull($row, 'nothing saved');
        $this->assertSame('coins', $row->gift_type);
        $this->assertSame(100, (int) $row->target);
    }

    public function test_an_existing_coins_gift_is_edited_with_the_days_box_empty(): void
    {
        $week = $this->week();
        $gift = DailyGift::create(['type' => $week, 'order' => 1, 'gift_type' => 'coins', 'target' => 50, 'expire' => null]);

        $response = $this->put("/admin/daily-gifts/{$week}/{$gift->id}", ['order' => 1, 'gift_type' => 'coins', 'target3' => 200, 'expire' => '']);

        $this->assertSame(200, (int) $gift->fresh()->target, 'the edit was refused: status ' . $response->getStatusCode() . ', ' . json_encode(session('errors')?->getBag('default')?->getMessages()));
    }

    public function test_a_gift_with_days_is_still_refused_when_the_days_box_is_empty(): void
    {
        $week = $this->week();
        $vip = $this->fillRow('o_vips', ['name' => 'QA-coins-vip']);
        $other = $this->fillRow('o_vips', ['name' => 'QA-coins-vip-2']);
        $gift = DailyGift::create(['type' => $week, 'order' => 1, 'gift_type' => 'vip', 'target' => $vip, 'expire' => 10]);

        $this->put("/admin/daily-gifts/{$week}/{$gift->id}", ['order' => 1, 'gift_type' => 'vip', 'target2' => $other, 'expire' => '']);
        $this->post("/admin/daily-gifts/{$week}", ['order' => 2, 'gift_type' => 'vip', 'target2' => $vip, 'expire' => '']);

        $this->assertSame($vip, (int) $gift->fresh()->target, 'a vip gift with no days was saved by the edit');
        $this->assertSame(1, DailyGift::where('type', $week)->count(), 'a vip gift with no days was created');
    }
}
