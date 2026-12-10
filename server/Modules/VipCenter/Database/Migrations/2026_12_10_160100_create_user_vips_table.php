<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** The VIPs a user owns: unopened in the bag, running, or stopped. Days start on first use. */
return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('user_vips')) {
            return;
        }
        Schema::create('user_vips', function (Blueprint $table): void {
            $table->id();
            $table->unsignedBigInteger('user_id')->index();
            $table->unsignedBigInteger('level_id')->index();
            $table->unsignedInteger('days')->default(0);
            $table->timestamp('used_at')->nullable();
            $table->timestamp('expires_at')->nullable();
            $table->boolean('active')->default(false);
            $table->string('source')->default('admin');
            $table->unsignedBigInteger('gifted_by')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('user_vips');
    }
};
