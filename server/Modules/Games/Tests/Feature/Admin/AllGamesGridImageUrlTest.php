<?php

namespace Modules\Games\Tests\Feature\Admin;

use App\Models\Admin;
use Modules\Games\Entities\AllGame;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\DB;
use Tests\Concerns\ProvisionsAdminRbac;
use Tests\TestCase;

/**
 * voice-room/meow-live-backend#159.
 *
 * all_games.image holds a RELATIVE path ("files/x.webp"). Every screen in this
 * panel turns such a path into a URL with getImagePath() — i.e. getDriverUrl(),
 * the url of the DEFAULT filesystem disk, which is also the storage_url the app
 * is handed by VersionController. The games grid was the exception: Encore's
 * ->image() displayer resolves against config('admin.upload.disk') instead, so
 * on any deploy whose default disk url differs from the laravel-admin upload
 * disk url (S3/CDN media) the thumbnails point at a host that does not serve
 * the file.
 *
 * The two disks are made to differ here on purpose — that is the only condition
 * under which the bug is observable.
 */
class AllGamesGridImageUrlTest extends TestCase
{
    use DatabaseTransactions;
    use ProvisionsAdminRbac;

    private const MEDIA_BASE = 'https://cdn.karim-159.test';

    public function test_the_games_grid_resolves_a_relative_image_path_against_the_media_disk(): void
    {
        $relative = $this->aGameWithARelativeImagePath();

        $html = $this->actingAs($this->gamesAdmin(), 'admin')
            ->get('/admin/all-games')
            ->assertOk()
            ->getContent();

        $this->assertStringContainsString(
            self::MEDIA_BASE . '/' . $relative,
            $html,
            'the grid does not build the thumbnail from the media disk (getImagePath)'
        );
        $this->assertStringNotContainsString(
            'https://panel.karim-159.test/storage/' . $relative,
            $html,
            'the grid still resolves the path against the laravel-admin upload disk'
        );
    }

    public function test_the_detail_page_resolves_it_the_same_way(): void
    {
        $relative = $this->aGameWithARelativeImagePath();
        $id = DB::table('all_games')->where('image', $relative)->value('id');

        $html = $this->actingAs($this->gamesAdmin(), 'admin')
            ->get('/admin/all-games/' . $id)
            ->assertOk()
            ->getContent();

        $this->assertStringContainsString(self::MEDIA_BASE . '/' . $relative, $html);
        $this->assertStringNotContainsString('https://panel.karim-159.test/storage/' . $relative, $html);
    }

    /**
     * One enabled game whose image column holds a relative path, with the media
     * disk and the laravel-admin upload disk pointed at different hosts.
     */
    private function aGameWithARelativeImagePath(): string
    {
        config([
            'filesystems.default'         => 's3',
            'filesystems.disks.s3.url'    => self::MEDIA_BASE,
            'admin.upload.disk'           => 'admin',
            'filesystems.disks.admin.url' => 'https://panel.karim-159.test/storage',
        ]);

        $relative = 'files/karim159_' . uniqid() . '.webp';

        DB::table('all_games')->insert([
            'custom_id'  => 'karim159-' . uniqid(),
            'name'       => 'Karim 159',
            'name_en'    => 'Karim 159',
            'image'      => $relative,
            'is_enable'  => 1,
            'type'       => AllGame::TYPE_UTD_GAMES,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        return $relative;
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
