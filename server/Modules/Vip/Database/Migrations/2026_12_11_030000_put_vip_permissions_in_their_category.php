<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/** The role form draws its tabs by the permission's category, so the panel's own pages must say they belong to VIP, not to nothing. */
return new class extends Migration
{
    private array $slugs = [
        'browse-vip-levels', 'create-vip-levels', 'edit-vip-levels', 'delete-vip-levels', 'show-vip-levels',
        'browse-vip-wares', 'create-vip-wares', 'edit-vip-wares', 'delete-vip-wares',
        'browse-vip-privileges', 'create-vip-privileges', 'edit-vip-privileges', 'delete-vip-privileges',
        'browse-vip-dedicate', 'create-vip-dedicate', 'edit-vip-dedicate', 'delete-vip-dedicate', 'show-vip-dedicate',
        'browse-vip-settings', 'create-vip-settings', 'edit-vip-settings', 'delete-vip-settings',
    ];

    public function up(): void
    {
        if (! Schema::hasTable('admin_permissions') || ! Schema::hasColumn('admin_permissions', 'category')) {
            return;
        }

        // the tab exists as a role category; without the row the permissions would have nowhere to be offered
        if (Schema::hasTable('role_categories') && ! DB::table('role_categories')->where('slug', 'vip')->exists()) {
            DB::table('role_categories')->insert([
                'slug' => 'vip',
                'name' => 'VIP',
                'type' => 'admin',
                'sort' => (int) DB::table('role_categories')->where('type', 'admin')->max('sort') + 1,
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        }

        DB::table('admin_permissions')->whereIn('slug', $this->slugs)->update(['category' => 'vip', 'updated_at' => now()]);
    }

    public function down(): void
    {
        if (Schema::hasTable('admin_permissions') && Schema::hasColumn('admin_permissions', 'category')) {
            DB::table('admin_permissions')->whereIn('slug', $this->slugs)->update(['category' => null]);
        }
    }
};
