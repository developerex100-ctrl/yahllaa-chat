<?php

declare(strict_types=1);

namespace Modules\GamesUtd\Support;

use App\Models\Setting;
use App\Support\SettingsGuardRule;

/**
 * What the games provider says about the generic settings saver: its card posts to its own screen (game-provider-setting), never to the
 * app-settings save. Fields of that card that reach the generic saver anyway (the card's inputs folded into an outer form) are refused
 * before anything is written, so the provider key is never stored as a plain settings row. Registered by the provider:
 * SettingsGuard::register('games_utd', new ProviderFormRule()).
 */
final class ProviderFormRule implements SettingsGuardRule
{
    /** the fields only the provider's card posts */
    private const CARD_FIELDS = ['provider_code', 'provider_name', 'app_key'];

    public function normalize(array $data): array
    {
        return $data;
    }

    public function refusal(array $data): ?string
    {
        $posted = array_values(array_intersect(self::CARD_FIELDS, array_map('strtolower', array_map('strval', array_keys($data)))));

        return $posted === [] ? null : __('protected_settings_not_saved_here', ['keys' => implode(', ', $posted)]);
    }

    public function activationRefusals(array $data): array
    {
        return [];
    }

    public function ownsKey(string $key): bool
    {
        return false;
    }

    public function keepsStoredOnBlank(string $key, mixed $value): bool
    {
        return false;
    }

    public function saving(Setting $setting): void
    {
    }
}
