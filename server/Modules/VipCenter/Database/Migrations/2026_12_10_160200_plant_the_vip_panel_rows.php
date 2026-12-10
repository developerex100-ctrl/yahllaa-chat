<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * The panel rows of this module: the sidebar section with its two pages, and the permissions the pages ask for.
 *
 * A module from the catalogue gets these from its feature.json when feature:install plants it; this one is the
 * server owner's own module and is switched on by hand, so it plants them itself. Idempotent: a second run finds
 * every row and writes nothing.
 */
return new class extends Migration
{
    /** @var array<string,array{0:string,1:string}> uri => [title, permission] */
    private array $pages = [
        'vip-levels' => ['VIP Levels', 'browse-vip-levels'],
        'vip-dedicate' => ['VIP Dedicate', 'browse-vip-dedicate'],
    ];

    /** @var array<string,array{0:string,1:string,2:string}> slug => [name, method, path] */
    private array $permissions = [
        'browse-vip-levels' => ['Browse VIP levels', 'GET', '/admin/vip-levels'],
        'create-vip-levels' => ['Create VIP levels', 'POST', '/admin/vip-levels'],
        'edit-vip-levels' => ['Edit VIP levels', 'PUT', '/admin/vip-levels/*'],
        'delete-vip-levels' => ['Delete VIP levels', 'DELETE', '/admin/vip-levels/*'],
        'show-vip-levels' => ['Show a VIP level', 'GET', '/admin/vip-levels/*'],
        'browse-vip-dedicate' => ['Browse the VIPs given', 'GET', '/admin/vip-dedicate'],
        'create-vip-dedicate' => ['Give a VIP', 'POST', '/admin/vip-dedicate'],
        'edit-vip-dedicate' => ['Edit a VIP given', 'PUT', '/admin/vip-dedicate/*'],
        'delete-vip-dedicate' => ['Take a VIP back', 'DELETE', '/admin/vip-dedicate/*'],
        'show-vip-dedicate' => ['Show a VIP given', 'GET', '/admin/vip-dedicate/*'],
    ];

    public function up(): void
    {
        if (! Schema::hasTable('admin_menu') || ! Schema::hasTable('admin_permissions')) {
            return;
        }

        $now = now();

        $sectionId = DB::table('admin_menu')
            ->where('parent_id', 0)
            ->where('title', 'VIP')
            ->value('id');

        if ($sectionId === null) {
            $sectionId = DB::table('admin_menu')->insertGetId([
                'parent_id' => 0,
                'order' => (int) DB::table('admin_menu')->where('parent_id', 0)->max('order') + 1,
                'title' => 'VIP',
                'icon' => 'fa-certificate',
                'uri' => null,
                'created_at' => $now,
                'updated_at' => $now,
            ]);
        }

        $order = 1;
        foreach ($this->pages as $uri => [$title, $permission]) {
            $exists = DB::table('admin_menu')->where('parent_id', $sectionId)->where('uri', $uri)->exists();
            if (! $exists) {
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
            }
            $order++;
        }

        foreach ($this->permissions as $slug => [$name, $method, $path]) {
            $permissionId = DB::table('admin_permissions')->where('slug', $slug)->value('id');
            if ($permissionId === null) {
                $permissionId = DB::table('admin_permissions')->insertGetId([
                    'name' => $name,
                    'slug' => $slug,
                    'http_method' => $method,
                    'http_path' => $path,
                    'created_at' => $now,
                    'updated_at' => $now,
                ]);
            }

            // Every role that exists keeps working; a new role is granted these from the Permissions screen.
            if (Schema::hasTable('admin_role_permissions') && Schema::hasTable('admin_roles')) {
                foreach (DB::table('admin_roles')->pluck('id') as $roleId) {
                    $granted = DB::table('admin_role_permissions')
                        ->where('role_id', $roleId)
                        ->where('permission_id', $permissionId)
                        ->exists();
                    if (! $granted) {
                        DB::table('admin_role_permissions')->insert([
                            'role_id' => $roleId,
                            'permission_id' => $permissionId,
                            'created_at' => $now,
                            'updated_at' => $now,
                        ]);
                    }
                }
            }
        }
    }

    public function down(): void
    {
        if (! Schema::hasTable('admin_menu')) {
            return;
        }

        $sectionId = DB::table('admin_menu')->where('parent_id', 0)->where('title', 'VIP')->value('id');
        if ($sectionId !== null) {
            DB::table('admin_menu')->where('parent_id', $sectionId)->delete();
            DB::table('admin_menu')->where('id', $sectionId)->delete();
        }

        if (Schema::hasTable('admin_permissions')) {
            $ids = DB::table('admin_permissions')->whereIn('slug', array_keys($this->permissions))->pluck('id')->all();
            if (Schema::hasTable('admin_role_permissions') && $ids !== []) {
                DB::table('admin_role_permissions')->whereIn('permission_id', $ids)->delete();
            }
            DB::table('admin_permissions')->whereIn('slug', array_keys($this->permissions))->delete();
        }
    }
};
