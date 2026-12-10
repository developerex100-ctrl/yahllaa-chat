<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/** The ware picked for each VIP privilege kind, plus the panel row and its permissions. */
return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('vip_wares')) {
            Schema::create('vip_wares', function (Blueprint $table): void {
                $table->increments('id');
                $table->string('privilege', 40)->unique();
                $table->unsignedInteger('ware_id')->default(0);
                $table->timestamps();
            });
        }

        if (! Schema::hasTable('admin_menu') || ! Schema::hasTable('admin_permissions')) {
            return;
        }

        $now = now();
        $sectionId = DB::table('admin_menu')->where('parent_id', 0)->where('title', 'VIP')->value('id');
        if ($sectionId === null) {
            return;
        }

        if (! DB::table('admin_menu')->where('parent_id', $sectionId)->where('uri', 'vip-wares')->exists()) {
            DB::table('admin_menu')->insert([
                'parent_id' => $sectionId,
                'order' => 3,
                'title' => 'VIP Wares',
                'icon' => '•',
                'uri' => 'vip-wares',
                'permission' => 'browse-vip-wares',
                'created_at' => $now,
                'updated_at' => $now,
            ]);
        }

        $rows = [
            ['browse-vip-wares', 'Browse the VIP wares', 'GET', '/admin/vip-wares'],
            ['edit-vip-wares', 'Pick the VIP wares', 'POST', '/admin/vip-wares'],
        ];
        foreach ($rows as [$slug, $name, $method, $path]) {
            $exists = DB::table('admin_permissions')->where('slug', $slug)->exists();
            if (! $exists) {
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
    }

    public function down(): void
    {
        Schema::dropIfExists('vip_wares');
    }
};
