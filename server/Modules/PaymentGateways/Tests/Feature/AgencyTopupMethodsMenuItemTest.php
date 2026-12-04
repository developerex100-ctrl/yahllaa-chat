<?php

declare(strict_types=1);

namespace Modules\PaymentGateways\Tests\Feature;

use App\Features\PanelMenuGate;
use App\Features\PanelSlotsApplier;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

/**
 * ZG report 12-02: the page of the methods a charging agent TOPS UP with (shipping-agency-payment-coins) had no row in the sidebar, so the app owner set the
 * withdraw methods and never found where to add the top-up ones (the Top up balance screen stayed empty). The feature now names it in panel_menu, under
 * Charging beside "Agency withdraw methods", and the installer and feature:upgrade plant it (insert-if-missing, once, recorded, deleted with the feature).
 */
final class AgencyTopupMethodsMenuItemTest extends TestCase
{
    use DatabaseTransactions;

    private const URI = 'shipping-agency-payment-coins';

    protected function setUp(): void
    {
        parent::setUp();
        Cache::flush();
        PanelMenuGate::useDefault(null);
    }

    protected function tearDown(): void
    {
        PanelMenuGate::useDefault(null);
        parent::tearDown();
    }

    /** the REAL panel_menu of the feature; $withTopup = false is what the previous release declared */
    private function manifest(bool $withTopup = true): array
    {
        $json = json_decode((string) file_get_contents(base_path('Modules/PaymentGateways/feature.json')), true);
        $menu = $json['slots']['panel_menu'];
        if (! $withTopup) {
            foreach ($menu as &$section) {
                $section['children'] = array_values(array_filter($section['children'] ?? [], fn ($c) => ($c['uri'] ?? null) !== self::URI));
            }
            unset($section);
        }

        return ['contract' => '2.1', 'slug' => 'payment_gateways', 'kind' => 'feature', 'version' => '1.0.0', 'slots' => ['panel_menu' => $menu]];
    }

    private function rows()
    {
        return DB::table('admin_menu')->where('uri', self::URI);
    }

    private function cleanSlate(): void
    {
        $ids = $this->rows()->pluck('id')->all();
        DB::table('admin_role_menu')->whereIn('menu_id', $ids)->delete();
        $this->rows()->delete();
        DB::table('feature_panel_rows')->where(['feature_slug' => 'payment_gateways', 'kind' => 'menu', 'ref_key' => self::URI])->delete();
    }

    public function test_the_feature_declares_the_page_in_charging_next_to_the_withdraw_methods_with_its_own_permission(): void
    {
        $children = [];
        foreach ($this->manifest()['slots']['panel_menu'] as $section) {
            if ($section['title'] === 'Charging') {
                $children = $section['children'];
            }
        }
        $uris = array_column($children, 'uri');
        $at = array_search(self::URI, $uris, true);

        $this->assertNotFalse($at, 'Charging has no row for ' . self::URI);
        $this->assertSame('agency-withdraw-methods', $uris[$at - 1], 'it sits right after the withdraw methods');
        $this->assertSame('Agency top-up methods', $children[$at]['title']);
        $this->assertSame('browse-shipping-agency-payment-coin', $children[$at]['permission']);
        $this->assertSame(1, count(array_keys($uris, self::URI, true)), 'declared once');
    }

    public function test_a_fresh_install_plants_it_once_in_the_charging_section(): void
    {
        $this->cleanSlate();
        $applier = new PanelSlotsApplier();

        $applier->apply($this->manifest(), 'payment_gateways');

        $this->assertSame(1, $this->rows()->count());
        $row = $this->rows()->first();
        $this->assertSame('Agency top-up methods', $row->title);
        $this->assertSame('browse-shipping-agency-payment-coin', $row->permission);
        $section = DB::table('admin_menu')->where('id', $row->parent_id)->first();
        $this->assertSame('Charging', $section->title);
        $this->assertSame(
            (int) $row->parent_id,
            (int) DB::table('admin_menu')->where('uri', 'agency-withdraw-methods')->value('parent_id'),
            'the same section as the withdraw methods'
        );
    }

    public function test_the_upgrade_of_a_server_that_has_the_feature_without_it_plants_it_and_a_second_run_plants_nothing(): void
    {
        $this->cleanSlate();
        $applier = new PanelSlotsApplier();
        $applier->apply($this->manifest(false), 'payment_gateways'); // the server as the last release left it
        $this->assertSame(0, $this->rows()->count(), 'the old release has no such row');
        $withdraw = (int) DB::table('admin_menu')->where('uri', 'agency-withdraw-methods')->count();

        $plan = $applier->plan($this->manifest(), 'payment_gateways');
        $this->assertSame(['menu:' . self::URI], array_values(array_filter($plan['plant'], fn ($r) => str_contains($r, self::URI))), 'the dry run names it');
        $this->assertSame(0, $this->rows()->count(), 'a dry run writes nothing');

        $applier->apply($this->manifest(), 'payment_gateways', true);
        $this->assertSame(1, $this->rows()->count());
        $this->assertSame(
            (int) DB::table('admin_menu')->where('uri', 'agency-withdraw-methods')->value('parent_id'),
            (int) $this->rows()->value('parent_id'),
            'in the section the server already has'
        );

        $again = $applier->plan($this->manifest(), 'payment_gateways');
        $this->assertSame([], array_values(array_filter($again['plant'], fn ($r) => str_contains($r, self::URI))), 'nothing left to plant');
        $applier->apply($this->manifest(), 'payment_gateways', true);
        $this->assertSame(1, $this->rows()->count(), 'run twice, one row');
        $this->assertSame($withdraw, (int) DB::table('admin_menu')->where('uri', 'agency-withdraw-methods')->count(), 'the other rows are not touched');
    }

    public function test_removing_the_feature_deletes_the_row_it_planted(): void
    {
        $this->cleanSlate();
        $applier = new PanelSlotsApplier();
        $applier->apply($this->manifest(), 'payment_gateways');
        $this->assertSame(1, $this->rows()->count());

        $applier->remove($this->manifest(), 'payment_gateways');

        $this->assertSame(0, $this->rows()->count());
        $this->assertFalse(DB::table('feature_panel_rows')->where(['feature_slug' => 'payment_gateways', 'ref_key' => self::URI])->exists());
    }

    public function test_the_page_carries_its_own_title_not_the_one_of_the_users_recharge_screen(): void
    {
        $title = (new \ReflectionMethod(\Modules\PaymentGateways\Admin\Controllers\ShippingAgencyPaymentCoinController::class, 'screenTitle'));
        $title->setAccessible(true);
        $agency = $title->invoke(new \Modules\PaymentGateways\Admin\Controllers\ShippingAgencyPaymentCoinController());
        $users = (new \ReflectionMethod(\Modules\PaymentGateways\Admin\Controllers\PaymentCoinController::class, 'screenTitle'));
        $users->setAccessible(true);

        $this->assertNotSame($users->invoke(new \Modules\PaymentGateways\Admin\Controllers\PaymentCoinController()), $agency);
        $this->assertSame('Agency top-up methods', $agency);
    }
}
