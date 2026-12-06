<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/*
 * One row per lucky send: what it cost, what it paid, and the two cuts. The unique batch key makes
 * a retried event insert nothing instead of paying twice.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('lucky_gift_rounds')) {
            return;
        }

        Schema::create('lucky_gift_rounds', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('user_id');
            $table->unsignedBigInteger('gift_id');
            $table->string('place_kind', 40)->nullable();
            $table->unsignedBigInteger('place_id')->default(0);
            $table->string('batch_key', 64)->unique();
            $table->unsignedBigInteger('bet_total')->default(0);
            $table->unsignedBigInteger('win_total')->default(0);
            $table->unsignedBigInteger('app_cut')->default(0);
            $table->unsignedBigInteger('host_cut')->default(0);
            $table->unsignedBigInteger('multiplier_bps')->default(0);
            $table->timestamps();
            $table->index(['user_id', 'created_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('lucky_gift_rounds');
    }
};
