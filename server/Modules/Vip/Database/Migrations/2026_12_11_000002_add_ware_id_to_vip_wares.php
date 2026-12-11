<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** The Store item a VIP Wares row points to (a frame, a bubble, an entrance): its id, so the VIP can hand it to the user's bag. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('f_vip__wares', function (Blueprint $table): void {
            $table->unsignedBigInteger('ware_id')->nullable()->after('type');
        });
    }

    public function down(): void
    {
        Schema::table('f_vip__wares', function (Blueprint $table): void {
            $table->dropColumn('ware_id');
        });
    }
};
