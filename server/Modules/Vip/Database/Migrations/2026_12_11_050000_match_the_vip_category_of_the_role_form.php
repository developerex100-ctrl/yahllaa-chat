<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/** The role form's tab is the role category row, slug "Vip" exactly: a permission filed under "vip" would draw no tab. */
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
        if (Schema::hasTable('admin_permissions') && Schema::hasColumn('admin_permissions', 'category')) {
            $tab = Schema::hasTable('role_categories') ? DB::table('role_categories')->whereRaw('lower(slug) = ?', ['vip'])->value('slug') : 'Vip';
            DB::table('admin_permissions')->whereIn('slug', $this->slugs)->update(['category' => $tab ?? 'Vip', 'updated_at' => now()]);
        }
    }

    public function down(): void
    {
        // nothing to undo: the category only decides which tab draws the permission
    }
};
