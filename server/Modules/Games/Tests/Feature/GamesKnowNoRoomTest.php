<?php

declare(strict_types=1);

namespace Modules\Games\Tests\Feature;

use Tests\TestCase;

/**
 * The games and their provider add-on know no room (owner 2026-11-06): the games tab, the catalogue API, the panel form, the texts and the
 * docs name a game and a screen, never a room, a seat or a mic. A feature that cannot be installed alone is not a feature a stranger can sell.
 *
 * Left out on purpose, each with its reason:
 *  - migrations, replays, the changelog and the signature: history of what already ran on live servers (a name cannot change);
 *  - the migration names and old table names that feature.json lists under slots.data, and migrations.inventory.json: they name files
 *    and tables that exist on live servers (the central cleanup of those tables is a later step);
 *  - Support/ProviderFields.php: the provider's own wire name, written once;
 *  - the tests' own fixtures and this file.
 */
final class GamesKnowNoRoomTest extends TestCase
{
    private const WORDS = '/(?<![a-z])rooms?(?![a-z])|room_|_room|roomid|غرف|mic[-_ ]?seat|game_seats|(?<![a-z])seats?(?![a-z])/iu';

    /** @return array<int, string> "file:word" of every mention */
    private function mentions(string $module): array
    {
        $hits = [];
        $it = new \RecursiveIteratorIterator(new \RecursiveDirectoryIterator(base_path($module), \FilesystemIterator::SKIP_DOTS));
        foreach ($it as $file) {
            $path = str_replace('\\', '/', $file->getPathname());
            if (! preg_match('/\.(php|json|md|yaml|yml|js|css)$/', $path)
                || preg_match('#/(Tests|Replays|Migrations)/|/CHANGELOG\.md$|/signature\.json$|/Database/migrations\.inventory\.json$|/Support/ProviderFields\.php$#', $path)) {
                continue;
            }
            $text = (string) file_get_contents($path);
            if (str_ends_with($path, '/feature.json')) {
                $json = json_decode($text, true);
                unset($json['slots']['data']);
                $text = (string) json_encode($json, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
            }
            $text = str_replace('voice-room/', '', $text);
            if (preg_match_all(self::WORDS, $text, $m)) {
                $hits[] = substr($path, strlen(str_replace('\\', '/', base_path())) + 1) . ' : ' . implode(', ', array_unique($m[0]));
            }
        }

        return $hits;
    }

    public function test_no_file_of_the_games_or_their_provider_add_on_names_a_room_a_seat_or_a_mic_seat(): void
    {
        $hits = $this->mentions('Modules/Games');

        $this->assertSame([], $hits, "words of the rooms in the games' files:\n" . implode("\n", $hits));
    }

    public function test_the_catalogue_route_is_named_for_what_it_lists_and_the_old_two_are_gone(): void
    {
        $uris = array_map(fn ($r) => $r->uri(), \Illuminate\Support\Facades\Route::getRoutes()->getRoutes());

        $this->assertContains('api/all-games1/v2/catalogue', $uris);
        $this->assertSame([], array_values(array_filter($uris, fn ($u) => str_starts_with($u, 'api/all-games1/') && preg_match('#room#i', $u))));
    }

    public function test_the_catalogue_column_is_screen_mode(): void
    {
        $this->assertTrue(\Illuminate\Support\Facades\Schema::hasColumn('all_games', 'screen_mode'));
        $this->assertFalse(\Illuminate\Support\Facades\Schema::hasColumn('all_games', 'in_room'));
    }
}
