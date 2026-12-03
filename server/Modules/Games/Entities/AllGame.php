<?php

namespace Modules\Games\Entities;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class AllGame extends Model
{
    /**
     * Catalog games brokered by UTD Games — the only source we carry.
     *
     * The value is 3 because that is the only type the app's launcher opens:
     * GamesView.openGame() renders an empty transparent sheet for anything
     * else, so a game stored as 4 shows a blank screen and nothing more. It
     * used to be 4, with a resource rewriting it to 3 on the way out; that
     * rewrite is gone, and every panel field offered 4 — the one value that
     * could not be launched. Stored rows were migrated.
     */
    public const TYPE_UTD_GAMES = 3;

    /** The provider shown for a row, by its provider_code. 'utd' is the code of Quantum Nexus (LeaderCC), the one provider today. */
    public const PROVIDER_NAMES = ['utd' => 'Quantum Nexus'];

    use HasFactory;
    use \App\Models\Concerns\TranslatableContent;

    /** the name is one box in the default language; the other languages come from the translation screen */
    protected function translatableFields(): array
    {
        return ['name' => ['max_length' => 191]];
    }

    protected $guarded = [];

    protected $casts = [
        'is_enable' => 'boolean',
    ];

    public function getScreenModeAttribute($value)
    {
        return $value === null ? 0 : $value;
    }
}
