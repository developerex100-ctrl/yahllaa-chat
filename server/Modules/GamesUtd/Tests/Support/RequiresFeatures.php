<?php

namespace Modules\GamesUtd\Tests\Support;

use Nwidart\Modules\Facades\Module;

/**
 * A few tests read what ANOTHER feature keeps: such a test calls `requireFeatures()` and runs when that feature is installed and open,
 * and says so when it is not, so the games alone are judged by their own behaviour.
 */
trait RequiresFeatures
{
    protected function requireFeatures(string ...$modules): void
    {
        foreach ($modules as $module) {
            if (! (Module::has($module) && Module::isEnabled($module))) {
                $this->markTestSkipped("needs the {$module} feature installed");
            }
        }
    }
}
