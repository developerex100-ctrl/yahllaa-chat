<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('badges')) {
            return;
        }

        Schema::create('badges', function (Blueprint $table): void {
            $table->id();
            $table->string('name')->unique();
            $table->integer('priority')->default(0);
            $table->string('image');
            $table->string('image_type', 20)->default('image');
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('badges');
    }
};
