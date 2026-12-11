<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/** The panel rows of the VIP feature: the section with its five pages and the permissions they ask for. */
return new class extends Migration
{
    private array $pages = [
        'vip-levels' => ['VIP Levels', 'browse-vip-levels'],
        'vip-wares' => ['VIP Wares', 'browse-vip-wares'],
        'vip-privileges' => ['VIP Privileges', 'browse-vip-privileges'],
        'vip-dedicate' => ['VIP Dedicate', 'browse-vip-dedicate'],
        'vip-settings' => ['VIP Settings', 'browse-vip-settings'],
    ];

    private array $permissions = [
        ['browse-vip-levels', 'Browse VIP levels', 'GET', '/admin/vip-levels'],
        ['create-vip-levels', 'Create VIP levels', 'POST', '/admin/vip-levels'],
        ['edit-vip-levels', 'Edit VIP levels', 'PUT', '/admin/vip-levels/*'],
        ['delete-vip-levels', 'Delete VIP levels', 'DELETE', '/admin/vip-levels/*'],
        ['browse-vip-wares', 'Browse VIP wares', 'GET', '/admin/vip-wares'],
        ['create-vip-wares', 'Create VIP wares', 'POST', '/admin/vip-wares'],
        ['edit-vip-wares', 'Edit VIP wares', 'PUT', '/admin/vip-wares/*'],
        ['delete-vip-wares', 'Delete VIP wares', 'DELETE', '/admin/vip-wares/*'],
        ['browse-vip-privileges', 'Browse VIP privileges', 'GET', '/admin/vip-privileges'],
        ['create-vip-privileges', 'Create VIP privileges', 'POST', '/admin/vip-privileges'],
        ['edit-vip-privileges', 'Edit VIP privileges', 'PUT', '/admin/vip-privileges/*'],
        ['delete-vip-privileges', 'Delete VIP privileges', 'DELETE', '/admin/vip-privileges/*'],
        ['browse-vip-dedicate', 'Browse the VIPs given', 'GET', '/admin/vip-dedicate'],
        ['create-vip-dedicate', 'Give a VIP', 'POST', '/admin/vip-dedicate'],
        ['edit-vip-dedicate', 'Edit a VIP given', 'PUT', '/admin/vip-dedicate/*'],
        ['delete-vip-dedicate', 'Take a VIP back', 'DELETE', '/admin/vip-dedicate/*'],
        ['browse-vip-settings', 'Browse VIP settings', 'GET', '/admin/vip-settings'],
        ['create-vip-settings', 'Create VIP settings', 'POST', '/admin/vip-settings'],
        ['edit-vip-settings', 'Edit VIP settings', 'PUT', '/admin/vip-settings/*'],
        ['delete-vip-settings', 'Delete VIP settings', 'DELETE', '/admin/vip-settings/*'],
    ];

    public function up(): void
    {
        if (! Schema::hasTable('admin_menu') || ! Schema::hasTable('admin_permissions')) {
            return;
        }

        $now = now();
        $sectionId = DB::table('admin_menu')->where('parent_id', 0)->where('title', 'VIP')->value('id');
        if ($sectionId === null) {
            $sectionId = DB::table('admin_menu')->insertGetId([
                'parent_id' => 0,
                'order' => (int) DB::table('admin_menu')->where('parent_id', 0)->max('order') + 1,
                'title' => 'VIP',
                'icon' => 'fa-crown',
                'uri' => null,
                'created_at' => $now,
                'updated_at' => $now,
            ]);
        }

        $order = 1;
        foreach ($this->pages as $uri => [$title, $permission]) {
            $row = DB::table('admin_menu')->where('parent_id', $sectionId)->where('uri', $uri)->first();
            if ($row === null) {
                DB::table('admin_menu')->insert([
                    'parent_id' => $sectionId,
                    'order' => $order,
                    'title' => $title,
                    'icon' => '•',
                    'uri' => $uri,
                    'permission' => $permission,
                    'created_at' => $now,
                    'updated_at' => $now,
                ]);
            } else {
                DB::table('admin_menu')->where('id', $row->id)->update([
                    'title' => $title,
                    'permission' => $permission,
                    'updated_at' => $now,
                ]);
            }
            $order++;
        }

        foreach ($this->permissions as [$slug, $name, $method, $path]) {
            if (DB::table('admin_permissions')->where('slug', $slug)->exists()) {
                continue;
            }
            DB::table('admin_permissions')->insert([
                'name' => $name,
                'slug' => $slug,
                'http_method' => $method,
                'http_path' => $path,
                'created_at' => $now,
                'updated_at' => $now,
            ]);
        }
    }

    public function down(): void
    {
    }
};
