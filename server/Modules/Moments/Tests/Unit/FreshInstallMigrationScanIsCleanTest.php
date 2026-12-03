<?php

declare(strict_types=1);

namespace Modules\Moment\Tests\Unit;

use App\Features\CreateGuard;
use App\Features\MigrationScanner;
use PHPUnit\Framework\TestCase;

/**
 * feature:install refuses a migration the install guard cannot read as safe, unless the signed manifest lists it in slots.data.legacy_migrations.
 * 2026_11_17_100000_widen_moment_gift_number_to_bigint (->change(), a create behind an && guard) was in neither state, so a buyer's clean install of
 * moments was refused. Every migration of the module that is not listed as legacy must pass the same three scans the installer runs.
 */
final class FreshInstallMigrationScanIsCleanTest extends TestCase
{
    private const MODULE = __DIR__ . '/../..';

    /** @return array<string, array{string}> */
    public static function migrations(): array
    {
        $files = glob(self::MODULE . '/Database/Migrations/*.php') ?: [];
        sort($files);

        return array_combine(array_map('basename', $files), array_map(fn ($f) => [$f], $files));
    }

    /** @dataProvider migrations */
    public function test_a_migration_that_is_not_legacy_passes_the_install_scan(string $file): void
    {
        $manifest = json_decode((string) file_get_contents(self::MODULE . '/feature.json'), true);
        $legacy = array_map('strval', (array) ($manifest['slots']['data']['legacy_migrations'] ?? []));
        if (in_array(basename($file), $legacy, true)) {
            $this->addToAssertionCount(1);

            return;
        }

        $src = (string) file_get_contents($file);
        $up = MigrationScanner::upSource($src);
        $allowed = (array) ($manifest['slots']['data']['tables'] ?? []);
        foreach ((array) ($manifest['slots']['data']['alters'] ?? []) as $a) {
            if (($a['kind'] ?? '') === 'dml') {
                $allowed[] = $a['table'];
            }
        }

        $this->assertNull(MigrationScanner::destructive($up), basename($file) . ' is destructive and not listed in legacy_migrations');
        $this->assertSame([], CreateGuard::unguarded($src), basename($file) . ' creates a table without a hasTable guard');
        $this->assertSame([], MigrationScanner::dml($up, 'moments', array_map('strval', $allowed)), basename($file) . ' writes outside the feature');
    }

    public function test_every_legacy_migration_is_a_file_of_the_module(): void
    {
        $manifest = json_decode((string) file_get_contents(self::MODULE . '/feature.json'), true);
        foreach ((array) $manifest['slots']['data']['legacy_migrations'] as $name) {
            $this->assertFileExists(self::MODULE . '/Database/Migrations/' . $name);
        }
    }

    public function test_the_widening_migration_is_listed_as_legacy(): void
    {
        $manifest = json_decode((string) file_get_contents(self::MODULE . '/feature.json'), true);
        $this->assertContains('2026_11_17_100000_widen_moment_gift_number_to_bigint.php', $manifest['slots']['data']['legacy_migrations']);
    }
}
