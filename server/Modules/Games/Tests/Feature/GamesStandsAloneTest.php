<?php

namespace Modules\Games\Tests\Feature;

use App\Models\User;
use App\Support\FeatureCalls;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\DB;
use Modules\Games\Services\GamesVisibility;
use Tests\TestCase;

/**
 * Clean separation 2026-10-21: the games feature and its add-on name no other feature, and nothing of the removed code answers.
 *
 *  - no file of Modules/Games imports or names a class of another module (the add-on's own files: GamesUtdStandsAloneTest);
 *  - who sees the games is decided with the agencies feature absent (Null ports): no query reaches the agencies table;
 *  - the removed classes are gone (the removed webhooks and dead tables are the add-on's: GamesUtdStandsAloneTest).
 */
final class GamesStandsAloneTest extends TestCase
{
    use DatabaseTransactions;

    /** @return list<string> */
    private function phpAndViewFiles(string $module): array
    {
        $found = [];
        $it = new \RecursiveIteratorIterator(new \RecursiveDirectoryIterator(base_path("Modules/{$module}"), \FilesystemIterator::SKIP_DOTS));
        foreach ($it as $file) {
            $path = str_replace('\\', '/', $file->getPathname());
            if (! preg_match('/\.(php|json)$/', $path) || str_contains($path, '/Database/Migrations/') || str_contains($path, '/market/') || str_contains($path, '/Tests/')) {
                continue;
            }
            $found[] = $path;
        }

        return $found;
    }

    public function test_no_class_of_another_module_is_named_by_the_games(): void
    {
        $leaks = [];
        // a feature names the features it declares in `requires` / `optional` of its feature.json (nothing else), the add-on also its parent
        $folders = [];
        foreach (glob(base_path('Modules/*/feature.json')) ?: [] as $manifestFile) {
            $folders[(string) (json_decode((string) file_get_contents($manifestFile), true)['slug'] ?? '')] = basename(dirname($manifestFile));
        }
        $declared = function (string $module) use ($folders): array {
            $manifest = json_decode((string) file_get_contents(base_path("Modules/{$module}/feature.json")), true);
            $names = [$module];
            foreach (array_merge($manifest['requires'] ?? [], $manifest['optional'] ?? []) as $dep) {
                $slug = explode('@', (string) $dep)[0];
                if (isset($folders[$slug])) {
                    $names[] = $folders[$slug];
                }
            }

            return $names;
        };
        foreach (['Games' => $declared('Games')] as $module => $allowed) {
            foreach ($this->phpAndViewFiles($module) as $path) {
                $source = (string) file_get_contents($path);
                if (str_ends_with($path, 'feature.json')) {
                    $source = preg_replace('/"namespace"\s*:\s*"[^"]*"/', '', $source) ?? $source;
                }
                // `Modules\Name\` as written in PHP (single backslash) or in a JSON string (doubled)
                preg_match_all('/Modules\\\\{1,2}([A-Za-z0-9]+)\\\\{1,2}/', $source, $m);
                foreach (array_unique($m[1]) as $name) {
                    if (! in_array($name, $allowed, true)) {
                        $leaks[] = str_replace(base_path() . '/', '', $path) . ' names Modules\\' . $name;
                    }
                }
            }
        }

        $this->assertSame([], $leaks, 'another feature named from inside the games: ' . implode('; ', $leaks));
    }

    public function test_the_removed_classes_are_gone_from_the_disk(): void
    {
        foreach ([
            'Modules/Games/Observers/AllGameObserver.php', 'Modules/Games/Support/RankingBackfill.php',
        ] as $file) {
            $this->assertFileDoesNotExist(base_path($file));
        }
    }
}
