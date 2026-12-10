<?php

declare(strict_types=1);

namespace Modules\Badges\Entities;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * A badge: a name, a priority and a picture. No kinds and no levels.
 */
class Badge extends Model
{
    protected $table = 'badges';

    protected $fillable = ['name', 'priority', 'image', 'image_type'];

    protected $casts = ['priority' => 'integer'];

    public function holders(): HasMany
    {
        return $this->hasMany(BadgeUser::class, 'badge_id');
    }
}
