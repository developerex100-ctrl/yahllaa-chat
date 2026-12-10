<?php

declare(strict_types=1);

namespace Modules\VipCenter\Entities;

use Illuminate\Database\Eloquent\Model;

/** The ware picked for one VIP privilege kind. */
class VipWare extends Model
{
    protected $table = 'vip_wares';

    protected $fillable = ['privilege', 'ware_id'];

    protected $casts = ['ware_id' => 'integer'];
}
