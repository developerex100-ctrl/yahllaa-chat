<?php

namespace Modules\GamesUtd\Tests\Feature;

use App\Models\AppFeature;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Cache;
use Tests\TestCase;

/**
 * W-109 (games_utd 2.1.26, owner 12-02): UTD Games is a feature of its own. It has no parent and its market page names no other feature;
 * `games` is an inner unit shipped inside it (`bundles`), so it stays a real `requires` (the tables are games'), and an old buyer's data is
 * never touched by the upgrade.
 */
final class GamesUtdIsAFeatureOfItsOwnTest extends TestCase
{
    use DatabaseTransactions;

    /** the words that name the games feature or its catalogue, per language: none may be in the page's `deps` (it needs Profile and the wallet only) */
    private const GAMES_FEATURE_WORDS = [
        'en' => ['Games', 'catalogue'],
        'ar' => ['الألعاب', 'الكتالوج'],
        'fr' => ['Jeux', 'catalogue'],
        'hi' => ['गेम्स', 'कैटलॉग'],
        'bn' => ['গেমস', 'ক্যাটালগ'],
        'ur' => ['گیمز', 'کیٹلاگ'],
        'tr' => ['Oyunlar', 'katalog'],
        'fa' => ['بازی', 'کاتالوگ'],
        'de' => ['Spiele', 'Katalog'],
        'ru' => ['Игры', 'Игр', 'каталог', 'Games'],
        'zh' => ['游戏', '目录'],
        'ko' => ['게임', '카탈로그'],
    ];

    private const LANGS = ['en', 'ar', 'fr', 'hi', 'bn', 'ur', 'tr', 'fa', 'de', 'ru', 'zh', 'ko'];

    /** @return array<string,mixed> */
    private function readJson(string $file): array
    {
        $data = json_decode((string) file_get_contents(base_path('Modules/GamesUtd/' . $file)), true);
        $this->assertIsArray($data, $file);

        return $data;
    }

    public function test_the_manifest_is_a_feature_without_a_parent_that_bundles_games(): void
    {
        $m = $this->readJson('feature.json');

        $this->assertSame('feature', $m['kind']);
        $this->assertArrayNotHasKey('parent', $m);
        $this->assertSame(['games'], $m['bundles']);
        $this->assertContains('games@^1', $m['requires'], 'the dependency on games is real (the tables are games\'): bundled, not dropped');
        $this->assertContains('profile@^2', $m['requires'], 'the bundled games unit asks for Profile (free on the market): the package is refused without it');
        $this->assertContains('base:features@1', $m['requires'], 'a feature with bundles needs the base level that can install a bundle');
        $this->assertNotContains($m['slug'], $m['bundles']);
        $this->assertGreaterThanOrEqual(0, version_compare($m['version'], '2.1.26'));
    }

    public function test_the_world_stays_an_addon_of_games_utd_and_never_of_games(): void
    {
        $w = $this->readJson('../GamesWorld/feature.json');

        $this->assertSame('games_utd', $w['parent']);
        $this->assertNotContains('games@^1', $w['requires']);
        $this->assertNotContains('games', $w['requires']);
        $this->assertSame('1.0.4', $w['version'], 'the world is not touched by W-109');
    }

    public function test_the_market_page_has_no_parent_requires_only_profile_and_no_games_feature_text_in_any_language(): void
    {
        $l = $this->readJson('market/listing.json');

        $this->assertSame('feature', $l['kind']);
        $this->assertSame([], $l['addon_of']);
        $this->assertSame(['profile'], $l['requires'], 'the buyer needs Profile, and only Profile');
        $this->assertEqualsCanonicalizing(self::LANGS, array_keys($l['t']));
        $this->assertEqualsCanonicalizing(self::LANGS, array_keys(self::GAMES_FEATURE_WORDS));
        foreach (self::LANGS as $lang) {
            $t = $l['t'][$lang];
            foreach (self::GAMES_FEATURE_WORDS[$lang] as $word) {
                $this->assertStringNotContainsStringIgnoringCase($word, $t['deps'], "$lang: the page must not name the games feature or its catalogue ($word)");
            }
            $this->assertStringNotContainsString('Quantum Nexus', $t['deps'], $lang);
            $this->assertStringContainsString('Profile', $t['deps'], "$lang: the page names the Profile feature the buyer needs");
            $this->assertStringContainsString('2026-12-02', $t['deps'], "$lang: the page says which App Go base the buyer needs");
            $this->assertStringContainsString('Quantum Nexus', implode(' ', $t['what']), "$lang: the provider's name stays visible");
            $this->assertCount(4, $t['what'], $lang);
            $text = json_encode($t, JSON_UNESCAPED_UNICODE);
            // the engine's name is built from two parts here: this file ships with the package and no shipped file may spell it
            $this->assertStringNotContainsStringIgnoringCase('live' . 'kit', $text, $lang);
            $this->assertStringNotContainsString("\u{0628}\u{0628}\u{0644}\u{0627}\u{0634}", $text, $lang);
            $this->assertStringNotContainsStringIgnoringCase('keeps the catalogue', $text, $lang);
        }
        $this->assertStringContainsString('free on the market', $l['t']['en']['deps']);
        $this->assertStringContainsString('Requires App Go base from 2026-12-02 or newer.', $l['t']['en']['deps']);
        $this->assertStringContainsString('home screen', $l['t']['en']['what'][3]);
        $this->assertStringNotContainsStringIgnoringCase('live', $l['t']['en']['what'][3], 'the live stream entry is not built yet: not promised');
    }

    public function test_the_upgrade_adds_no_migration_and_moves_no_data(): void
    {
        $files = array_map('basename', glob(base_path('Modules/GamesUtd/Database/Migrations/*.php')) ?: []);
        sort($files);

        $this->assertSame('2026_11_26_100000_create_the_world_launch_token_and_purchase_tables.php', end($files), '2.1.26 is code and texts only');
    }

    public function test_an_old_buyers_switch_row_is_left_as_it_is(): void
    {
        AppFeature::query()->updateOrCreate(['slug' => 'games'], ['status' => 1, 'name' => 'games']);
        AppFeature::query()->updateOrCreate(['slug' => 'games_utd'], ['status' => 0, 'name' => 'UTD Games Feature']);
        Cache::flush();

        $migration = require base_path('Modules/GamesUtd/Database/Migrations/2026_10_20_100000_open_the_games_utd_switch_row.php');
        $migration->up();

        $this->assertSame(0, (int) AppFeature::query()->where('slug', 'games_utd')->value('status'), 'an existing row, closed by the owner, is never opened');
        $this->assertSame(1, AppFeature::query()->where('slug', 'games_utd')->count());
    }
}
