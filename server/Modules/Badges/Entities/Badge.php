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

    protected $fillable = ['name', 'priority', 'default_days', 'price', 'for_sale', 'prize_source', 'image', 'image_type', 'aspect'];

    protected $casts = ['priority' => 'integer', 'default_days' => 'integer', 'price' => 'integer', 'for_sale' => 'boolean', 'aspect' => 'float'];

    public function holders(): HasMany
    {
        return $this->hasMany(BadgeUser::class, 'badge_id');
    }

    protected static function booted(): void
    {
        // The picture's own width/height, read from the stored file once, on save. An animation (svga/vap) or an
        // unreadable file keeps the aspect the admin typed, or 1.
        static::saving(function (Badge $badge): void {
            if (! $badge->isDirty('image') || (string) $badge->image === '') {
                return;
            }
            try {
                $path = function_exists('getImagePath') ? (string) getImagePath($badge->image) : (string) $badge->image;
                $local = public_path(ltrim((string) parse_url($path, PHP_URL_PATH), '/'));
                $file = is_file($local) ? $local : storage_path('app/public/' . ltrim((string) $badge->image, '/'));
                $info = is_file($file) ? @getimagesize($file) : false;
                if (is_array($info) && ($info[0] ?? 0) > 0 && ($info[1] ?? 0) > 0) {
                    $badge->aspect = round($info[0] / $info[1], 3);
                }
            } catch (\Throwable) {
                // keep whatever aspect it has
            }
        });
    }
}
