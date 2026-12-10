<?php

declare(strict_types=1);

namespace Modules\Badges\Entities;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * One badge a user holds: for a number of days (expires_at) or forever (null).
 */
class BadgeUser extends Model
{
    protected $table = 'badge_users';

    protected $fillable = ['badge_id', 'user_id', 'source', 'given_at', 'expires_at', 'position', 'shown'];

    protected $casts = [
        'badge_id' => 'integer',
        'user_id' => 'integer',
        'given_at' => 'datetime',
        'expires_at' => 'datetime',
        'position' => 'integer',
        'shown' => 'boolean',
    ];

    public function badge(): BelongsTo
    {
        return $this->belongsTo(Badge::class, 'badge_id');
    }
}
