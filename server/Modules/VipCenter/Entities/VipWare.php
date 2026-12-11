<?php

declare(strict_types=1);

namespace Modules\VipCenter\Entities;

use Illuminate\Database\Eloquent\Model;

/** The ware picked for one VIP privilege kind. */
class VipWare extends Model
{
    protected $table = 'vip_wares';

    protected $fillable = ['level_id', 'privilege', 'ware_id'];

    protected $casts = ['level_id' => 'integer', 'ware_id' => 'integer'];
}
