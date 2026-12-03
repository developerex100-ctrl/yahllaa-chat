<?php

namespace Modules\Games\Services;

use App\Models\User;
use Illuminate\Support\Facades\DB;
use Modules\Games\Support\UnlockConditions;

/**
 * Who sees games. Single source of the decision: `/my-data` ships it as `game_available` and the app follows that flag.
 *
 * The owner's rule (2026-11-08): the games are hidden by default. The first time a user meets ANY condition the installed features
 * register in `games.unlock_conditions` (UnlockConditions), the games open for him for good: the moment is written to f_games__unlocks
 * and the games stay visible after the condition is gone (a VIP that ended, a level that dropped). The games name no feature: they
 * loop over the registered conditions.
 *
 * The per-user admin switch (users.can_play: 2 = always show, 3 = always hide) wins over everything, an unlock included.
 */
class GamesVisibility
{
    public const FORCE_SHOW = 2;
    public const FORCE_HIDE = 3;

    /** @var array<int,bool> unlocked users seen in this request */
    private array $known = [];

    /**
     * @param  bool  $record  false = read only: a condition that is met shows the games but nothing is written (a user card of someone else)
     * @return array{unlocked: bool, met: ?string, override: ?bool, visible: bool}
     */
    public function decide(User $user, bool $record = true): array
    {
        $override = match ((int) $user->can_play) {
            self::FORCE_SHOW => true,
            self::FORCE_HIDE => false,
            default => null,
        };

        $unlocked = $this->isUnlocked((int) $user->getKey());
        $met = null;
        if (! $unlocked && $user->getKey() !== null) {
            $met = UnlockConditions::firstMet((int) $user->getKey());
            if ($met !== null) {
                if ($record) {
                    $this->unlock((int) $user->getKey(), $met);
                }
                $unlocked = true;
            }
        }

        return ['unlocked' => $unlocked, 'met' => $met, 'override' => $override, 'visible' => $override ?? $unlocked];
    }

    public function visible(User $user): bool
    {
        return $this->decide($user)['visible'];
    }

    /** the same answer without writing anything (the user card of another person: opening a profile never opens the games for its owner) */
    public function seen(User $user): bool
    {
        return $this->decide($user, false)['visible'];
    }

    public function isUnlocked(int $userId): bool
    {
        if ($userId <= 0) {
            return false;
        }

        return $this->known[$userId] ??= DB::table('f_games__unlocks')->where('user_id', $userId)->exists();
    }

    /** the games stay open for this user from now on; the first condition that opened them is kept */
    public function unlock(int $userId, string $conditionKey): void
    {
        DB::table('f_games__unlocks')->insertOrIgnore(['user_id' => $userId, 'condition_key' => $conditionKey, 'unlocked_at' => now()]);
        $this->known[$userId] = true;
    }
}
