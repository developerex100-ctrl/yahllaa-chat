<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** The VIP levels the panel designs: a number, a price, a duration and the privileges it carries. */
return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('vip_levels')) {
            return;
        }
        Schema::create('vip_levels', function (Blueprint $table): void {
            $table->id();
            $table->unsignedInteger('number')->unique();
            $table->string('name');
            $table->string('image')->default('');
            $table->string('image_type')->default('');
            $table->string('background')->default('');
            $table->string('color_page', 9)->default('#111111');
            $table->string('color_gold', 9)->default('#FFD700');
            $table->string('color_light', 9)->default('#FFF3B0');
            $table->unsignedBigInteger('price')->default(0);
            $table->unsignedInteger('days')->default(30);
            $table->unsignedInteger('pin_chats')->default(0);
            $table->text('privileges')->nullable();
            $table->boolean('enabled')->default(true);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('vip_levels');
    }
};
