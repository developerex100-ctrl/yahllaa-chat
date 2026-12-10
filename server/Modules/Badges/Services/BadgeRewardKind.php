<?php

declare(strict_types=1);

namespace Modules\Badges\Services;

use App\Rewards\Contracts\RewardKind;
use App\Services\AppFeatureService;
use App\Services\Rewards\GrantOrigin;
use App\Services\Rewards\GrantOutcome;
use App\Services\Rewards\RewardSpec;
use App\Services\Rewards\SkipReason;
use Modules\Badges\Admin\Selectables\Badges as BadgePicker;
use Modules\Badges\Entities\Badge;

/**
 * A badge as a prize: every reward form (daily prize, ranking, role rewards, milestones, levels, the super package) offers it
 * as soon as this module is on, and a winner is given the badge for the days the form names. A user who already holds it has
 * it extended, never duplicated.
 */
final class BadgeRewardKind implements RewardKind
{
    public function key(): string
    {
        return 'badge';
    }

    public function label(): string
    {
        return trans('badges::feature.reward_badge');
    }

    public function available(): bool
    {
        return AppFeatureService::isEnable('lencana');
    }

    public function offeredAt(string $surface): bool
    {
        return true;
    }

    public function isAmount(): bool
    {
        return false;
    }

    public function selectable(): ?array
    {
        return ['selectable' => BadgePicker::class, 'field' => 'target_badge', 'days' => true];
    }

    public function check(RewardSpec $spec): ?SkipReason
    {
        if (! $this->available()) {
            return SkipReason::FeatureClosed;
        }

        return Badge::query()->whereKey((int) $spec->target)->exists() ? null : SkipReason::TargetMissing;
    }

    public function grant(int $userId, RewardSpec $spec, GrantOrigin $origin): GrantOutcome
    {
        if (($reason = $this->check($spec)) !== null) {
            return GrantOutcome::skipped($reason);
        }

        app(BadgeAwarder::class)->award($userId, (int) $spec->target, $spec->duration->inDays(), 'prize:' . $origin->value());

        return GrantOutcome::granted();
    }

    public function labels(array $targets): array
    {
        $out = [];
        foreach (Badge::query()->whereKey($targets)->get() as $badge) {
            $out[(int) $badge->id] = ['name' => (string) $badge->name, 'image' => $badge->image ? (string) $badge->image : null];
        }

        return $out;
    }
}
