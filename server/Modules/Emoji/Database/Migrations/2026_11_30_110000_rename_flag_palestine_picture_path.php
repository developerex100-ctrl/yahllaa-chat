<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Storage;

/**
 * Owner rule 2026-11-29: "Palestine" only, everywhere the name shows. The picture path of the seeded flag (row 482) is sent by the API and shown
 * on the panel's show page, so it follows the name: files/emojis/flags/flag-palestinian-territories.webp becomes flag-palestine.webp. Only that
 * row, only when its whole path is the old one. The file on the public disk is moved with it when it is there (and the new name is free); when
 * the file is not there nothing is moved. Nothing is deleted but the old file after its copy exists. Safe to run any number of times.
 */
return new class extends Migration
{
    private const ID = 482;

    private const OLD = 'files/emojis/flags/flag-palestinian-territories.webp';

    private const NEW = 'files/emojis/flags/flag-palestine.webp';

    public function up(): void
    {
        $this->move(self::OLD, self::NEW);
    }

    public function down(): void
    {
        $this->move(self::NEW, self::OLD);
    }

    private function move(string $from, string $to): void
    {
        if (! Schema::hasTable('emojis')) {
            return;
        }
        if (DB::table('emojis')->where('id', self::ID)->where('emoji', $from)->doesntExist()) {
            return;
        }
        // The file is copied BEFORE the row changes: a copy that throws leaves the row on the old path (the picture still shows) and a re-run finishes the job.
        $disk = Storage::disk('public');
        if ($disk->exists($from) && ! $disk->exists($to)) {
            $disk->copy($from, $to);
        }
        DB::table('emojis')->where('id', self::ID)->where('emoji', $from)->update(['emoji' => $to]);
        if ($disk->exists($from) && $disk->exists($to)) {
            $disk->delete($from);
        }
    }
};
