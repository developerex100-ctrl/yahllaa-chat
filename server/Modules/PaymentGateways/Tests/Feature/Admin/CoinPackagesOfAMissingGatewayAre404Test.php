<?php

declare(strict_types=1);

namespace Modules\PaymentGateways\Tests\Feature\Admin;

use App\Models\Admin;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\DB;
use Tests\Concerns\ProvisionsAdminRbac;
use Tests\TestCase;

/**
 * ZG 12-02 (Snapy): the app owner opened /admin/coins/ID (the word ID, copied from a guide) and saved a package: the id became 0 and the insert died with a
 * database error (payment_gateway_id cannot be null), three times. A gateway that is not there (a word, a number no row has) is a 404 on the list, the
 * form and the save, and nothing is written.
 */
final class CoinPackagesOfAMissingGatewayAre404Test extends TestCase
{
    use DatabaseTransactions;
    use ProvisionsAdminRbac;
    use \Modules\PaymentGateways\Tests\Support\RequiresFeatures;

    private function admin(): Admin
    {
        $id = DB::table('admin_users')->insertGetId([
            'email' => 'qa-cm-' . uniqid(), 'password' => bcrypt('x'), 'name' => 'QA CM', 'type' => 'employee',
            'created_at' => now(), 'updated_at' => now(),
        ]);
        DB::table('admin_role_users')->insert(['role_id' => $this->adminRoleId('administrator'), 'user_id' => $id, 'created_at' => now(), 'updated_at' => now()]);
        Admin::flushAllCachedPermissions();

        return Admin::find($id);
    }

    public function test_a_word_or_an_unknown_number_for_the_gateway_is_a_404_on_the_list_and_the_form(): void
    {
        $admin = $this->actingAs($this->admin(), 'admin');

        foreach (['ID', '0', '987654321'] as $bad) {
            $admin->get('/admin/coins/' . $bad)->assertNotFound();
            $admin->get('/admin/coins/' . $bad . '/create')->assertNotFound();
        }
    }

    public function test_a_package_saved_for_a_missing_gateway_is_a_404_and_writes_nothing(): void
    {
        $before = DB::table('coins')->count();

        $this->actingAs($this->admin(), 'admin')->post('/admin/coins/ID', ['usd' => '10', 'coin' => '10000'])->assertNotFound();

        $this->assertSame($before, DB::table('coins')->count());
    }

    public function test_a_real_gateway_still_opens_its_packages_and_saves_one(): void
    {
        $gateway = (int) DB::table('payment_coins')->insertGetId([
            'title' => 'QA-CM-METHOD', 'package_type' => 'shipping_agency', 'status' => 0, 'type' => 'manual_transfer',
            'created_at' => now(), 'updated_at' => now(),
        ]);
        $admin = $this->actingAs($this->admin(), 'admin');

        $admin->get('/admin/coins/' . $gateway)->assertOk();
        $admin->get('/admin/coins/' . $gateway . '/create')->assertOk();
        $admin->post('/admin/coins/' . $gateway, ['usd' => '10', 'coin' => '10000', 'status' => 'on']);

        $this->assertSame(1, DB::table('coins')->where('payment_gateway_id', $gateway)->count(), 'the package is saved on its gateway');
    }
}
