<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('badge_users')) {
            return;
        }

        Schema::create('badge_users', function (Blueprint $table): void {
            $table->id();
            $table->unsignedBigInteger('badge_id');
            $table->unsignedBigInteger('user_id');
            $table->string('source', 64)->default('admin');
            $table->timestamp('given_at')->nullable();
            $table->timestamp('expires_at')->nullable();
            $table->integer('position')->nullable();
            $table->boolean('shown')->default(true);
            $table->timestamps();

            $table->unique(['badge_id', 'user_id']);
            $table->index('user_id');
            $table->index('expires_at');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('badge_users');
    }
};
