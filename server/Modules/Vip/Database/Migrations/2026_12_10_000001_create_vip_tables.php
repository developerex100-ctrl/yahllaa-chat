<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('f_vip__levels', function (Blueprint $t) {
            $t->id();
            $t->unsignedTinyInteger('level')->unique();
            $t->string('name', 40);
            $t->unsignedBigInteger('price_coins')->default(0);
            $t->unsignedInteger('days')->default(30);
            $t->unsignedInteger('award_exp')->default(0);
            $t->string('color', 9)->default('#E8C26A');
            $t->string('badge_url')->nullable();
            $t->string('frame_url')->nullable();
            $t->string('bubble_url')->nullable();
            $t->string('entrance_url')->nullable();
            $t->string('card_url')->nullable();
            $t->boolean('can_buy')->default(true);
            $t->boolean('can_gift')->default(true);
            $t->boolean('is_open')->default(true);
            $t->timestamps();
        });
        Schema::create('f_vip__wares', function (Blueprint $t) {
            $t->id();
            $t->unsignedTinyInteger('level')->index();
            $t->string('section', 20)->default('identity'); // identity | assets
            $t->string('item', 30); // frame,title,name,badge,entry_banner,profile_card,chat_bubble,chat_color,...
            $t->unsignedSmallInteger('type')->default(0);
            $t->string('title', 60);
            $t->string('media_url')->nullable();
            $t->string('value')->nullable();
            $t->unsignedSmallInteger('sort')->default(0);
            $t->timestamps();
            $t->unique(['level', 'item']);
        });
        Schema::create('f_vip__privileges', function (Blueprint $t) {
            $t->id();
            $t->unsignedTinyInteger('level')->index();
            $t->unsignedSmallInteger('kind');
            $t->string('name', 60);
            $t->string('icon_url')->nullable();
            $t->string('mode', 10)->default('static'); // static | switch
            $t->boolean('user_switch')->default(false);
            $t->timestamps();
            $t->unique(['level', 'kind']);
        });
        Schema::create('f_vip__bag', function (Blueprint $t) {
            $t->id();
            $t->unsignedBigInteger('user_id')->index();
            $t->unsignedTinyInteger('level');
            $t->timestamp('expires_at')->nullable()->index();
            $t->timestamp('activated_at')->nullable();
            $t->boolean('is_worn')->default(false);
            $t->json('switches')->nullable(); // {kind: bool}
            $t->string('source', 20)->default('buy');
            $t->timestamps();
            $t->unique(['user_id', 'level']);
        });
        Schema::create('f_vip__gift_history', function (Blueprint $t) {
            $t->id();
            $t->unsignedBigInteger('sender_id')->index();
            $t->unsignedBigInteger('receiver_id')->index();
            $t->unsignedTinyInteger('level');
            $t->unsignedInteger('days');
            $t->unsignedBigInteger('price_coins');
            $t->timestamps();
        });
        Schema::create('f_vip__settings', function (Blueprint $t) {
            $t->id();
            $t->string('key', 60)->unique();
            $t->text('value')->nullable();
            $t->timestamps();
        });
    }

    public function down(): void
    {
        foreach (['f_vip__settings','f_vip__gift_history','f_vip__bag','f_vip__privileges','f_vip__wares','f_vip__levels'] as $t) {
            Schema::dropIfExists($t);
        }
    }
};
