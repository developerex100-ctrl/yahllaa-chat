<?php

declare(strict_types=1);

namespace App\Support\VoiceRooms;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * The medals a user wears, on a server that has no Medals feature.
 *
 * Modules/VoiceRooms 1.5.202 eagerly loads `owner.medals.achievementLevel.achievement` and
 * `owner.enabledMedals` on every room query, but neither relation is defined anywhere in the
 * base: they come from the Medals feature ($29 in the App Go market), which this install does
 * not own. Without them every room list and room screen ends in
 * "Call to undefined relationship [medals] on model [App\\Models\\User]".
 *
 * The Voice Rooms folder cannot be patched: it is covered by its signature.json and its slug is
 * reserved, so one edited byte or a missing signature makes the loader refuse the whole feature.
 * So the relations are answered from here instead: AppServiceProvider registers `medals` and
 * `enabledMedals` on User while no Medals feature is enabled, each as a relation that matches
 * nothing (1 = 0) so no missing table is ever queried. The room payload then says "no medals",
 * which is the truth on this server.
 */
final class MedalStub extends Model
{
    /** A base-owned, always empty table that carries the medal columns modules filter on. */
    protected $table = 'medal_stub';

    public $timestamps = false;

    protected $guarded = [];

    /** The level a medal belongs to: the same empty set, so the nested eager load resolves. */
    public function achievementLevel(): BelongsTo
    {
        return $this->belongsTo(self::class, 'id', 'id');
    }

    /** The picture of a level: likewise nothing. */
    public function achievement(): BelongsTo
    {
        return $this->belongsTo(self::class, 'id', 'id');
    }
}
