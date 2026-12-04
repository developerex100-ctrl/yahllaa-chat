<?php

declare(strict_types=1);

namespace App\Console\Commands;

use App\Features\FeatureAssets;
use App\Features\ModuleStatuses;
use Illuminate\Console\Command;

/**
 * Copies the public files of every enabled feature (Modules/<X>/Resources/public) to public/. feature:install does this for the
 * feature it installs; this is for a checkout or a deploy whose features were switched on by modules_statuses.json.
 */
class FeatureAssetsCommand extends Command
{
    protected $signature = 'feature:assets';

    protected $description = 'Publish the public files (images, animations, css, js) of the enabled features to public/';

    public function handle(): int
    {
        $statuses = (string) config('modules.activators.file.statuses-file', base_path('modules_statuses.json'));
        $total = 0;
        $failed = 0;
        foreach ((new ModuleStatuses($statuses))->all() as $module => $enabled) {
            if ($enabled !== true) {
                continue;
            }
            // one feature that cannot publish does not keep the others' files away: the app container runs this at start (#1331)
            try {
                $total += FeatureAssets::publish(base_path('Modules/' . $module));
            } catch (\Throwable $e) {
                $failed++;
                $this->error("Feature assets of {$module} NOT published: {$e->getMessage()}");
            }
        }
        $this->info("Feature assets published: {$total} file(s) written.");

        return $failed === 0 ? self::SUCCESS : self::FAILURE;
    }
}
