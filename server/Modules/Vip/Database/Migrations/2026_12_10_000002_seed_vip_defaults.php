<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    public function up(): void
    {
        $now = now();
        $levels = [
            1 => [30000, '#C9A45C', 100], 2 => [60000, '#D4AF6A', 200], 3 => [120000, '#DDB872', 400],
            4 => [250000, '#E5C27D', 800], 5 => [500000, '#EBCB86', 1600], 6 => [1000000, '#F1D38F', 3200],
            7 => [2000000, '#F7DD9C', 6400],
        ];
        foreach ($levels as $lv => [$price, $color, $exp]) {
            DB::table('f_vip__levels')->insertOrIgnore([
                'level' => $lv, 'name' => "VIP $lv", 'price_coins' => $price, 'days' => 30,
                'award_exp' => $exp, 'color' => $color, 'created_at' => $now, 'updated_at' => $now,
            ]);
            $identity = ['frame' => 'Frame', 'title' => 'Title', 'name' => 'Name', 'badge' => 'Badge',
                'entry_banner' => 'Entry Banner', 'profile_card' => 'Profile Card', 'chat_bubble' => 'Chat Bubble', 'chat_color' => 'Chat Color'];
            $s = 0;
            foreach ($identity as $item => $title) {
                DB::table('f_vip__wares')->insertOrIgnore([
                    'level' => $lv, 'section' => 'identity', 'item' => $item, 'type' => $item === 'chat_color' ? 18 : 0,
                    'title' => $title, 'value' => $item === 'chat_color' ? $color : null, 'sort' => $s++,
                    'created_at' => $now, 'updated_at' => $now,
                ]);
            }
            foreach (['entrance' => 'Entrance', 'gif_avatar' => 'GIF Avatar', 'room_theme' => 'Room Theme'] as $item => $title) {
                if ($item === 'gif_avatar' && $lv < 4) continue;
                DB::table('f_vip__wares')->insertOrIgnore([
                    'level' => $lv, 'section' => 'assets', 'item' => $item, 'title' => $title, 'sort' => $s++,
                    'created_at' => $now, 'updated_at' => $now,
                ]);
            }
            // privilege => minimum level
            $privs = [18 => [1, 'Name color', 'static', false], 20 => [2, 'Hide last seen', 'switch', true],
                29 => [3, 'Hide read receipts', 'switch', true], 13 => [3, 'Hide visits', 'switch', true],
                19 => [4, 'Hide country', 'switch', true], 22 => [4, 'GIF avatar', 'static', false],
                9 => [5, 'Kick protection', 'static', false], 15 => [6, 'Ban protection', 'static', false],
                16 => [6, 'Hidden room', 'switch', true], 17 => [7, 'Anonymous entry', 'switch', true]];
            foreach ($privs as $kind => [$min, $name, $mode, $us]) {
                if ($lv < $min) continue;
                DB::table('f_vip__privileges')->insertOrIgnore([
                    'level' => $lv, 'kind' => $kind, 'name' => $name, 'mode' => $mode, 'user_switch' => $us,
                    'created_at' => $now, 'updated_at' => $now,
                ]);
            }
        }
        foreach (['gift_enabled' => '1', 'gift_friends_only' => '0', 'gift_min_level' => '1', 'default_days' => '30'] as $k => $v) {
            DB::table('f_vip__settings')->insertOrIgnore(['key' => $k, 'value' => $v, 'created_at' => $now, 'updated_at' => $now]);
        }
    }

    public function down(): void
    {
    }
};
