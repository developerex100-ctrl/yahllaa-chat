<?php

declare(strict_types=1);

namespace Modules\VipCenter\Entities;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/** One VIP a user owns. */
class UserVip extends Model
{
    protected $table = 'user_vips';

    protected $fillable = ['user_id', 'level_id', 'days', 'used_at', 'expires_at', 'active', 'source', 'gifted_by'];

    protected $casts = [
        'days' => 'integer',
        'used_at' => 'datetime',
        'expires_at' => 'datetime',
        'active' => 'boolean',
    ];

    public function level(): BelongsTo
    {
        return $this->belongsTo(VipLevel::class, 'level_id');
    }
}
