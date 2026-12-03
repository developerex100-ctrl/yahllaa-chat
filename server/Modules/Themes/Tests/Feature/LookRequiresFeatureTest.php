<?php

declare(strict_types=1);

namespace Modules\Themes\Tests\Feature;

use App\Models\AppFeature;
use App\Support\FeatureSwitch;
use App\Support\VersionPayload;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Cache;
use Modules\Themes\Services\DeclaredLooks;
use Modules\Themes\Services\ThemeBook;
use Tests\TestCase;

/**
 * A look that works only with another feature (the four-tab bar and the party bar are the voice rooms' tabs) is declared with `requires_features`:
 * on a server that has no voice rooms (a live-only app) it is not offered, a template leaves it out, and a theme that stored it draws the default.
 */
final class LookRequiresFeatureTest extends TestCase
{
    use DatabaseTransactions;

    protected function tearDown(): void
    {
        FeatureSwitch::useManifests(null);
        parent::tearDown();
    }

    private function manifests(bool $withRooms): void
    {
        $m = ['themes' => ['slug' => 'themes', 'module' => 'Themes', 'app_switch' => 'themes']];
        if ($withRooms) {
            $m['voice_rooms'] = ['slug' => 'voice_rooms', 'module' => 'VoiceRooms', 'app_switch' => 'voice_rooms'];
        }
        FeatureSwitch::useManifests(fn (): array => $m);
        FeatureSwitch::flush();
    }

    private function switchOf(string $slug, int $status): void
    {
        AppFeature::updateOrCreate(['slug' => $slug], ['name' => $slug, 'status' => $status]);
        Cache::forget("app_feature_status_{$slug}");
        FeatureSwitch::flush();
        DeclaredLooks::flush();
    }

    /** @return list<string> */
    private function shellLooks(): array
    {
        return array_keys(DeclaredLooks::all()['layout.shell']['looks']);
    }

    public function test_a_look_of_a_feature_that_is_not_installed_is_not_declared_nor_offered(): void
    {
        $this->switchOf('themes', 1);
        $this->manifests(false);
        $this->switchOf('voice_rooms', 1);

        $this->assertSame(['classic', 'keep_alive'], $this->shellLooks(), 'no voice rooms: neither the party bar nor the four-tab bar');
        $this->assertSame(['classic', 'keep_alive'], array_keys(DeclaredLooks::offered()['layout.shell']['looks']));
        $this->assertFalse(DeclaredLooks::has('layout.shell', 'audio_social'));
    }

    public function test_the_look_comes_with_the_feature_and_goes_when_it_is_switched_off(): void
    {
        $this->switchOf('themes', 1);
        $this->manifests(true);
        $this->switchOf('voice_rooms', 1);
        $this->assertContains('audio_social', $this->shellLooks());
        $this->assertContains('party', $this->shellLooks());
        $this->assertContains('party', array_keys(DeclaredLooks::offered()['layout.shell']['looks']));

        $this->switchOf('voice_rooms', 0);
        $this->assertNotContains('audio_social', $this->shellLooks());
        $this->assertNotContains('party', $this->shellLooks());
    }

    public function test_a_theme_that_stored_the_look_draws_the_default_when_the_feature_is_gone(): void
    {
        $this->switchOf('themes', 1);
        $this->manifests(true);
        $this->switchOf('voice_rooms', 1);
        $theme = ThemeBook::save(null, 'mico', ['layout.shell' => 'audio_social', 'layout.bottom_bar' => 'mico'], fromTemplate: true);
        ThemeBook::activate($theme->id);
        Cache::flush();
        $this->assertSame('audio_social', ((array) VersionPayload::value('theme')['looks'])['layout.shell'] ?? null);

        $this->switchOf('voice_rooms', 0);
        Cache::flush();
        $looks = (array) VersionPayload::value('theme')['looks'];
        $this->assertArrayNotHasKey('layout.shell', $looks, 'the app is not told a bar whose tabs are not there: it draws the default');
        $this->assertSame('mico', $looks['layout.bottom_bar'] ?? null, 'the rest of the theme stays');
        $this->assertSame('audio_social', $theme->looks()->where('point', 'layout.shell')->value('look_id'), 'and the stored row stays for when the feature is back');
    }

    public function test_a_save_of_the_form_without_the_feature_keeps_the_asleep_look_and_it_is_back_with_the_feature(): void
    {
        $this->switchOf('themes', 1);
        $this->manifests(true);
        $this->switchOf('voice_rooms', 1);
        $theme = ThemeBook::save(null, 'mico', ['layout.shell' => 'audio_social', 'layout.bottom_bar' => 'mico'], fromTemplate: true);

        $this->switchOf('voice_rooms', 0);
        ThemeBook::save($theme->id, 'mico', ['layout.bottom_bar' => 'floating']);
        $this->assertSame('audio_social', $theme->looks()->where('point', 'layout.shell')->value('look_id'), 'the form cannot show the asleep look, so a save does not drop it');
        $this->assertSame('floating', $theme->looks()->where('point', 'layout.bottom_bar')->value('look_id'), 'and what the admin changed is saved');

        $this->switchOf('voice_rooms', 1);
        ThemeBook::activate($theme->id);
        Cache::flush();
        $this->assertSame('audio_social', ((array) VersionPayload::value('theme')['looks'])['layout.shell'] ?? null, 'the feature is back: the look is back');
    }

    public function test_a_post_of_such_a_look_is_refused_without_the_feature(): void
    {
        $this->switchOf('themes', 1);
        $this->manifests(false);
        $this->expectException(\Illuminate\Validation\ValidationException::class);
        ThemeBook::save(null, 'forged', ['layout.shell' => 'party']);
    }

    public function test_the_manifest_rule_checks_requires_features(): void
    {
        $item = fn (mixed $needs): array => [['point' => 'prof.me', 'label' => 'prof::l.me', 'looks' => [['id' => 'classic', 'label' => 'prof::l.c', 'default' => true], ['id' => 'grid', 'label' => 'prof::l.g', 'requires_features' => $needs]]]];
        $codes = fn (mixed $needs): array => array_column(DeclaredLooks::problems($item($needs), ['slug' => 'prof']), 'code');

        $this->assertSame([], $codes(['voice_rooms']));
        $this->assertContains('theme_look_requires_features', $codes('voice_rooms'));
        $this->assertContains('theme_look_requires_features', $codes([7]));
    }
}
