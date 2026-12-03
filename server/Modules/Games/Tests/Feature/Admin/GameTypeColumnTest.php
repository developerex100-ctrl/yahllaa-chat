<?php

namespace Modules\Games\Tests\Feature\Admin;

use App\Models\Admin;
use Modules\Games\Entities\AllGame;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\DB;
use Tests\Concerns\ProvisionsAdminRbac;
use Tests\TestCase;

/**
 * W-102b (owner 12-01: the provider's name stays): the type column of the catalogue (admin/all-games) names the game's provider,
 * read from the row's provider_code. Every row today is 'utd', which is Quantum Nexus, whatever type it was stored with
 * (an older import stored 0, 1, 2 or 4, and the column used to show an empty cell for those).
 * A code the catalogue does not know shows as it is stored, escaped, and is never called Quantum Nexus.
 */
class GameTypeColumnTest extends TestCase
{
    use DatabaseTransactions;
    use ProvisionsAdminRbac;

    public function test_every_utd_row_names_quantum_nexus_whatever_type_it_is_stored_with(): void
    {
        $names = [];
        foreach ([0, 1, 2, AllGame::TYPE_UTD_GAMES, 4] as $i => $type) {
            $names[$i] = 'W102b type probe ' . $i;
            DB::table('all_games')->insert([
                'custom_id' => 'w102b-' . $i . '-' . uniqid(), 'name' => $names[$i], 'name_en' => $names[$i], 'image' => 'files/w102.webp',
                'is_enable' => 1, 'type' => $type, 'created_at' => now(), 'updated_at' => now(),
            ]);
        }
        $other = 'W102b other provider probe';
        DB::table('all_games')->insert([
            'custom_id' => 'w102b-other-' . uniqid(), 'name' => $other, 'name_en' => $other, 'image' => 'files/w102.webp',
            'is_enable' => 1, 'type' => AllGame::TYPE_UTD_GAMES, 'provider_code' => '<b>later_co</b>', 'created_at' => now(), 'updated_at' => now(),
        ]);

        $html = $this->actingAs($this->gamesAdmin(), 'admin')->get('/admin/all-games')->assertOk()->getContent();

        foreach ($names as $i => $name) {
            $this->assertSame('utd', DB::table('all_games')->where('name', $name)->value('provider_code'), 'the row takes the default provider code');
            $this->assertSame(1, preg_match('#<tr[^>]*>(?:(?!</tr>).)*' . preg_quote($name, '#') . '(?:(?!</tr>).)*</tr>#s', $html, $row), "the row {$name} is not in the grid");
            $this->assertStringContainsString('Quantum Nexus', $row[0], "the row {$name} (stored type {$i}) does not name its provider");
        }

        $this->assertSame(1, preg_match('#<tr[^>]*>(?:(?!</tr>).)*' . preg_quote($other, '#') . '(?:(?!</tr>).)*</tr>#s', $html, $row), 'the other provider row is not in the grid');
        $this->assertStringNotContainsString('Quantum Nexus', $row[0], 'a code the catalogue does not know is not called Quantum Nexus');
        $this->assertStringContainsString('&lt;b&gt;later_co&lt;/b&gt;', $row[0], 'the unknown code shows as stored, escaped');
        $this->assertStringNotContainsString('<b>later_co</b>', $row[0]);
    }

    /**
     * Employee holding the two slugs the pages under test enforce
     * (MainController::index -> browse-games, ::show -> show-games).
     *
     * A refusal here would not fail the test: Encore answers it through
     * Pjax::respond(), which calls exit and kills the PHPUnit process.
     */
    private function gamesAdmin(): Admin
    {
        $suffix = uniqid();

        $adminId = DB::table('admin_users')->insertGetId([
            'email'   => 'karim-159-' . $suffix,
            'password'   => bcrypt('x'),
            'name'       => 'karim',
            'type'       => 'employee',
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $roleId = $this->adminRoleId('karim-159-' . $suffix, ['name' => 'Karim 159']);

        DB::table('admin_role_users')->insert([
            'role_id'    => $roleId,
            'user_id'    => $adminId,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        foreach (['browse-games', 'show-games'] as $slug) {
            $permissionId = DB::table('admin_permissions')->where('slug', $slug)->value('id');
            $this->assertNotNull($permissionId, "admin_permissions has no row for {$slug}");

            DB::table('admin_role_permissions')->insert([
                'role_id'       => $roleId,
                'permission_id' => (int) $permissionId,
                'created_at'    => now(),
                'updated_at'    => now(),
            ]);
        }

        Admin::flushAllCachedPermissions();

        return Admin::find($adminId);
    }
}
