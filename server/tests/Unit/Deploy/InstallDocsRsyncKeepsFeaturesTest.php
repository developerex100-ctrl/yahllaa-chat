<?php

declare(strict_types=1);

namespace Tests\Unit\Deploy;

use PHPUnit\Framework\TestCase;

/** The published base has no Modules/ folder, so a `rsync --delete` that does not exclude it wipes the installed features of the server. */
class InstallDocsRsyncKeepsFeaturesTest extends TestCase
{
    private const REQUIRED = ['--exclude=Modules/', "--exclude='modules_statuses*.json'"];

    public function test_every_rsync_delete_in_docs_keeps_the_features(): void
    {
        $seen = 0;
        $bad = [];
        foreach (glob(dirname(__DIR__, 3).'/docs/*.md') as $file) {
            foreach (file($file) as $n => $line) {
                $missing = self::missing($line);
                if ($missing === null) {
                    continue;
                }
                $seen++;
                if ($missing !== []) {
                    $bad[] = basename($file).':'.($n + 1).' lacks '.implode(' ', $missing);
                }
            }
        }
        $this->assertGreaterThan(0, $seen, 'no rsync --delete found in docs: the check looks at nothing');
        $this->assertSame([], $bad);
    }

    public function test_the_check_catches_a_delete_without_the_exclusions(): void
    {
        $this->assertSame(self::REQUIRED, self::missing('rsync -a --delete --exclude=.env --exclude=storage/ new/ old/'));
        $this->assertSame([], self::missing("rsync -a --delete --exclude=Modules/ --exclude='modules_statuses*.json' new/ old/"));
        $this->assertNull(self::missing('rsync it as in step 2'));
    }

    /** null: not an rsync --delete line; otherwise the exclusions it lacks. */
    private static function missing(string $line): ?array
    {
        if (! preg_match('/\brsync\b.*--delete\b/', $line)) {
            return null;
        }

        return array_values(array_filter(self::REQUIRED, fn ($e) => ! str_contains($line, $e)));
    }
}
