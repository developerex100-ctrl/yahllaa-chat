<?php

namespace Modules\Vip\Models;

use Illuminate\Database\Eloquent\Model;

class VipWare extends Model
{
    protected $table = 'f_vip__wares';
    protected $guarded = ['id'];

    /** the four colour boxes of the panel form are only a way to write `value`: they are not columns and must never reach the SQL */
    protected static function booted(): void
    {
        static::saving(function (self $ware): void {
            foreach (['color_1', 'color_2', 'color_3', 'color_4'] as $box) {
                unset($ware->attributes[$box]);
            }
        });
    }
    protected $casts = ['switches' => 'array', 'expires_at' => 'datetime', 'activated_at' => 'datetime', 'is_worn' => 'bool', 'user_switch' => 'bool', 'can_buy' => 'bool', 'can_gift' => 'bool', 'is_open' => 'bool'];
}
