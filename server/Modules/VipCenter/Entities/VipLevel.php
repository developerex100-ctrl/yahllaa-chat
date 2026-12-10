<?php

declare(strict_types=1);

namespace Modules\VipCenter\Entities;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

/** One VIP level: the number, the look, the price, the duration and the privileges it carries. */
class VipLevel extends Model
{
    protected $table = 'vip_levels';

    protected $fillable = [
        'number', 'name', 'image', 'image_type', 'background',
        'color_page', 'color_gold', 'color_light',
        'price', 'days', 'pin_chats', 'privileges', 'enabled',
    ];

    protected $casts = [
        'number' => 'integer',
        'price' => 'integer',
        'days' => 'integer',
        'pin_chats' => 'integer',
        'enabled' => 'boolean',
    ];

    /** The VIPs of this level that users hold (used for the holders column in the panel). */
    public function holders(): HasMany
    {
        return $this->hasMany(UserVip::class, 'level_id');
    }

    /**
     * The privileges arrive from the panel as an array (the checkbox list) and live in the column as a JSON list.
     * Encore hands the value over before the model is written, so the conversion belongs here and not in a callback.
     */
    public function setPrivilegesAttribute($value): void
    {
        if (is_array($value)) {
            $out = [];
            foreach ($value as $key => $item) {
                if (is_int($key)) {
                    // a plain list: the privilege kinds are the values
                    if (is_string($item) && $item !== '') {
                        $out[] = $item;
                    }

                    continue;
                }
                // the checkbox shape: privilege kind => 0/1
                if ($item) {
                    $out[] = (string) $key;
                }
            }
            $value = json_encode(array_values(array_unique($out)));
        } elseif ($value === null || $value === '') {
            $value = json_encode([]);
        }

        $this->attributes['privileges'] = $value;
    }

    /** @return list<string> the privilege kinds this level carries */
    public function privilegeList(): array
    {
        $raw = $this->privileges;
        if (is_string($raw)) {
            $raw = json_decode($raw, true);
        }

        return is_array($raw) ? array_values(array_filter(array_map('strval', $raw))) : [];
    }
}
