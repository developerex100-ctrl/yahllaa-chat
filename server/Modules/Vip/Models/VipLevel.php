<?php

namespace Modules\Vip\Models;

use Illuminate\Database\Eloquent\Model;

class VipLevel extends Model
{
    protected $table = 'f_vip__levels';
    protected $guarded = ['id'];
    protected $casts = ['switches' => 'array', 'expires_at' => 'datetime', 'activated_at' => 'datetime', 'is_worn' => 'bool', 'user_switch' => 'bool', 'can_buy' => 'bool', 'can_gift' => 'bool', 'is_open' => 'bool'];
}
