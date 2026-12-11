<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * A role form draws only the permissions a feature declares as its own, so the panel pages of this module have to be recorded
 * against the feature (feature.json carries the slug "vipcenter") or an admin can never be given them.
 */
return new class extends Migration
{
    private const FEATURE = 'vipcenter';

    private array $slugs = [
        'browse-vip-levels', 'create-vip-levels', 'edit-vip-levels', 'delete-vip-levels', 'show-vip-levels',
        'browse-vip-wares', 'create-vip-wares', 'edit-vip-wares', 'delete-vip-wares',
        'browse-vip-privileges', 'create-vip-privileges', 'edit-vip-privileges', 'delete-vip-privileges',
        'browse-vip-dedicate', 'create-vip-dedicate', 'edit-vip-dedicate', 'delete-vip-dedicate', 'show-vip-dedicate',
        'browse-vip-settings', 'create-vip-settings', 'edit-vip-settings', 'delete-vip-settings',
    ];

    public function up(): void
    {
        if (! Schema::hasTable('feature_panel_rows') || ! Schema::hasTable('admin_permissions')) {
            return;
        }

        foreach ($this->slugs as $slug) {
            $id = DB::table('admin_permissions')->where('slug', $slug)->value('id');
            if ($id === null) {
                continue;
            }
            if (DB::table('feature_panel_rows')->where('feature_slug', self::FEATURE)->where('kind', 'permission')->where('ref_key', $slug)->exists()) {
                continue;
            }
            DB::table('feature_panel_rows')->insert([
                'feature_slug' => self::FEATURE,
                'kind' => 'permission',
                'ref_key' => $slug,
                'ref_id' => $id,
                'created_at' => now(),
            ]);
        }
    }

    public function down(): void
    {
        if (Schema::hasTable('feature_panel_rows')) {
            DB::table('feature_panel_rows')->where('feature_slug', self::FEATURE)->where('kind', 'permission')->whereIn('ref_key', $this->slugs)->delete();
        }
    }
};
