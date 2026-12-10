<?php

declare(strict_types=1);

namespace Modules\VipCenter\Entities;

use Illuminate\Database\Eloquent\Model;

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
