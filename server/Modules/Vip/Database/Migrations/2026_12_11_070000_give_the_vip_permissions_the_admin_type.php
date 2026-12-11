<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/** The role form lists a permission only when it carries the admin type in the pivot; a permission the module created itself has none. */
return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('permission_types') || ! Schema::hasTable('admin_permissions')) {
            return;
        }
        $ids = DB::table('admin_permissions')->where('slug', 'like', 'vip-%')->orWhereIn('slug', [
            'browse-vip-levels', 'edit-vip-levels', 'browse-vip-wares', 'edit-vip-wares', 'browse-vip-privileges',
            'edit-vip-privileges', 'browse-vip-dedicate', 'edit-vip-dedicate', 'browse-vip-settings', 'edit-vip-settings',
        ])->pluck('id');
        foreach ($ids as $id) {
            DB::table('permission_types')->updateOrInsert(
                ['permission_id' => $id, 'type' => 'admin'],
                ['created_at' => now(), 'updated_at' => now()]
            );
        }
    }

    public function down(): void
    {
        // the pivot row is what makes the role form show the permission: nothing to undo
    }
};
