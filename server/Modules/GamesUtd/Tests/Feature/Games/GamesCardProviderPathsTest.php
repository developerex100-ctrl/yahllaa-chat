<?php

declare(strict_types=1);

namespace Modules\GamesUtd\Tests\Feature\Games;

use App\Models\Admin;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\App;
use Illuminate\Support\Facades\DB;
use Tests\Concerns\ProvisionsAdminRbac;
use Tests\TestCase;

/**
 * W-102b (owner 12-01: the provider's name stays, it will be advertised): the Games card of Third Party settings names the provider,
 * Quantum Nexus, and shows the three paths it really calls, `api/leader-cc-game/*`, with the titles translated in both languages.
 * The neutral alias `utd-games/*` of W-102 is gone, so the card must not show it.
 */
final class GamesCardProviderPathsTest extends TestCase
{
    use DatabaseTransactions;
    use ProvisionsAdminRbac;

    private function admin(): Admin
    {
        $adminId = DB::table('admin_users')->insertGetId([
            'email' => 'w102b-' . uniqid(), 'password' => bcrypt('x'), 'name' => 'w102b',
            'type' => 'employee', 'created_at' => now(), 'updated_at' => now(),
        ]);
        $roleId = $this->adminRoleId('administrator');
        DB::table('admin_role_users')->insert(['role_id' => $roleId, 'user_id' => $adminId, 'created_at' => now(), 'updated_at' => now()]);
        $permissionId = DB::table('admin_permissions')->insertGetId([
            'name' => 'All permission ' . uniqid(), 'slug' => '*-' . uniqid(),
            'http_method' => '', 'http_path' => '*', 'created_at' => now(), 'updated_at' => now(),
        ]);
        DB::table('admin_role_permissions')->insert(['role_id' => $roleId, 'permission_id' => $permissionId, 'created_at' => now(), 'updated_at' => now()]);
        Admin::flushAllCachedPermissions();

        return Admin::find($adminId);
    }

    public function test_the_settings_page_names_the_provider_and_shows_its_three_paths(): void
    {
        $html = $this->actingAs($this->admin(), 'admin')->get('/admin/third-party-settings?svc=tp-games')->assertOk()->getContent();

        foreach (['get-user-info', 'change-balance', 'make-up-orders'] as $endpoint) {
            $this->assertStringContainsString(url('api/leader-cc-game/' . $endpoint), $html, $endpoint);
        }
        foreach (['Quantum Nexus', 'Get user info', 'Change balance', 'Make up orders', 'Paths Quantum Nexus calls on this server (reference only)'] as $text) {
            $this->assertStringContainsString($text, $html, $text);
        }
        $this->assertStringNotContainsString('utd-games', $html, 'the W-102 alias is gone, the card must not point at it');
    }

    public function test_the_card_names_the_provider_with_translated_titles_in_both_languages(): void
    {
        $this->actingAs($this->admin(), 'admin');

        foreach ([
            'en' => ['Game provider · Quantum Nexus', 'Get user info', 'Change balance', 'Make up orders', 'Paths Quantum Nexus calls on this server (reference only)'],
            'ar' => ['مزود اللعبة · Quantum Nexus', 'جلب بيانات اللاعب', 'تعديل الرصيد', 'تعويض الطلبات', 'المسارات اللي Quantum Nexus بتنادي عليها في السيرفر ده (للاطلاع)'],
        ] as $locale => $texts) {
            App::setLocale($locale);
            $card = view('games_utd::admin.settings.game')->render();

            foreach ($texts as $text) {
                $this->assertStringContainsString(e($text), $card, "{$locale}: {$text}");
            }
            foreach (['get-user-info', 'change-balance', 'make-up-orders'] as $endpoint) {
                $this->assertStringContainsString('api/leader-cc-game/' . $endpoint, $card, "{$locale}: {$endpoint}");
            }
            $this->assertStringNotContainsString('utd-games', $card, "{$locale}: the card points at the removed alias");
        }
    }
}
