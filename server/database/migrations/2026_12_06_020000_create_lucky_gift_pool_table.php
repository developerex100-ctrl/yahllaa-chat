<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/*
 * One row holds the shared pool every lucky send feeds and every win is paid from. The contribution
 * is what is left of the price after the app's and the host's shares, so the pool only grows while
 * the payout table stays under it.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('lucky_gift_pool')) {
            Schema::create('lucky_gift_pool', function (Blueprint $table) {
                $table->id();
                $table->unsignedBigInteger('balance')->default(0);
                $table->unsignedInteger('app_share_bps')->default(100);
                $table->unsignedInteger('host_share_bps')->default(1000);
                $table->unsignedInteger('daily_win_cap')->default(0);
                $table->unsignedInteger('winning_sound_threshold')->default(500);
                $table->timestamps();
            });
        }

        if (DB::table('lucky_gift_pool')->where('id', 1)->doesntExist()) {
            DB::table('lucky_gift_pool')->insert([
                'id' => 1,
                'balance' => 0,
                'app_share_bps' => 100,
                'host_share_bps' => 1000,
                'daily_win_cap' => 0,
                'winning_sound_threshold' => 500,
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('lucky_gift_pool');
    }
};
