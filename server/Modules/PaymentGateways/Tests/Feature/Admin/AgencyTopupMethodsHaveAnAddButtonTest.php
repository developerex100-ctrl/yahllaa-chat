<?php

declare(strict_types=1);

namespace Modules\PaymentGateways\Tests\Feature\Admin;

use App\Models\Admin;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\DB;
use Tests\Concerns\ProvisionsAdminRbac;
use Tests\TestCase;

/**
 * ZG report 12-02: an app owner opened /admin/shipping-agency-payment-coins on a server with no agent method and found no way to add one ("No edit
 * option"): the list drew no Add button for any admin, because the shared grid switched it off for both screens. The agents' rows are made by hand there,
 * so the button shows on that screen to who may create; the users' screen (rows planted by the add-ons) still has none.
 */
final class AgencyTopupMethodsHaveAnAddButtonTest extends TestCase
{
    use DatabaseTransactions;
    use ProvisionsAdminRbac;
    use \Modules\PaymentGateways\Tests\Support\RequiresFeatures;

    private const AGENTS = '/admin/shipping-agency-payment-coins';
    private const USERS = '/admin/payment-coins';

    private function admin(string $role, ?string $grant = null): Admin
    {
        $id = DB::table('admin_users')->insertGetId([
            'email' => 'qa-add-' . uniqid(), 'password' => bcrypt('x'), 'name' => 'QA ADD', 'type' => 'employee',
            'created_at' => now(), 'updated_at' => now(),
        ]);
        $roleId = $this->adminRoleId($role);
        DB::table('admin_role_users')->insert(['role_id' => $roleId, 'user_id' => $id, 'created_at' => now(), 'updated_at' => now()]);
        Admin::flushAllCachedPermissions();

        return Admin::find($id);
    }

    private function body(Admin $admin, string $url): string
    {
        return (string) $this->actingAs($admin, 'admin')->get($url)->assertOk()->getContent();
    }

    public function test_the_agents_screen_draws_an_add_button_for_who_may_create(): void
    {
        $html = $this->body($this->admin('administrator'), self::AGENTS);

        $this->assertStringContainsString(self::AGENTS . '/create', $html, 'no way to add an agent top-up method');
    }

    public function test_the_users_screen_still_has_no_add_button(): void
    {
        $html = $this->body($this->admin('administrator'), self::USERS);

        $this->assertStringNotContainsString(self::USERS . '/create', $html);
    }

    public function test_a_top_up_method_row_leads_to_its_coin_packages_and_the_packages_lead_back_to_it(): void
    {
        $id = (int) DB::table('payment_coins')->insertGetId([
            'title' => 'QA-ADD-AGENT-METHOD', 'package_type' => 'shipping_agency', 'status' => 0, 'type' => 'manual_transfer',
            'created_at' => now(), 'updated_at' => now(),
        ]);
        $admin = $this->admin('administrator');

        $list = $this->body($admin, self::AGENTS);
        $this->assertStringContainsString('/admin/coins/' . $id, $list, 'the row has no way to its packages: the agent sees "No packages in this method"');

        $packages = $this->body($admin, '/admin/coins/' . $id);
        $this->assertStringContainsString('/admin/coins/' . $id . '/create', $packages);
        $this->assertStringContainsString(self::AGENTS, $packages, 'Back goes to the agents screen');
    }
}
