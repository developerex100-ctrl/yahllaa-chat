<?php

/*
 * One-off: takes the retired week_start / week_end rows out of `settings` and `configs` (#1314), after copying them verbatim into
 * retired_week_settings_backup_20261023. Run by Salim, once per database, AFTER the code is deployed (the upgrade runs the migration
 * 2026_12_03_100000_freeze_the_open_week_once_for_the_fixed_sunday_week, which freezes the open week by itself). NOT a migration: it must not run on a deploy by itself.
 *
 *   php deploy/oneoff/retire-week-settings.php            dry run: says whether it may run and how many rows it would move, writes nothing
 *   php deploy/oneoff/retire-week-settings.php --apply    copies and deletes in one transaction
 *
 * It refuses (exit 1, changes nothing) until that migration is recorded as run.
 */

require __DIR__ . '/../../vendor/autoload.php';
$app = require __DIR__ . '/../../bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();

$result = App\Support\RetireWeekSettings::run(in_array('--apply', $argv, true));

switch ($result['status']) {
    case 'refused':
        if (! empty($result['readers'])) {
            echo "REFUSED: these features still read the week setting, and would fall to Monday without it:
  " . implode("
  ", $result['readers']) . "
Nothing was changed.
";
            exit(1);
        }
        if (! empty($result['backup'])) {
            echo "REFUSED: the backup table already holds the old week and " . $result['rows'] . " row(s) were planted after it. Look at them by hand; nothing was changed.
";
            exit(1);
        }
        echo "REFUSED: the migration " . App\Support\RetireWeekSettings::FREEZE_MIGRATION . " has not run on this database (deploy the code and let the upgrade run it). Nothing was changed.\n";
        exit(1);
    case 'nothing':
        echo "nothing to do: the two rows are already gone\n";
        exit(0);
    case 'dry':
        echo "dry run: {$result['rows']} row(s) would be copied to the backup and deleted. Run with --apply.\n";
        exit(0);
    default:
        echo "moved {$result['rows']} row(s) to the backup and deleted them\n";
        exit(0);
}
