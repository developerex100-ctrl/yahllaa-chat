<?php

namespace Modules\Emoji\Tests\Feature;

use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

/** Owner rule 2026-11-29: "Palestine" only. The seeded flag is "Flag Palestine"; a server that has the old name gets it by the migration. */
class FlagPalestineNameTest extends TestCase
{
    use DatabaseTransactions;

    private function migration(): object
    {
        return require dirname(__DIR__, 2) . '/Database/Migrations/2026_11_30_100000_rename_flag_palestinian_territories_to_flag_palestine.php';
    }

    private function row(string $name, string $nameEn, string $path): int
    {
        $category = DB::table('emoji_categories')->value('id');

        return DB::table('emojis')->insertGetId([
            'pid' => 0, 'name' => $name, 'name_en' => $nameEn, 'emoji' => $path, 't_length' => 1, 'enable' => 1, 'sort' => 1,
            'image_type' => 'webp', 'emoji_category_id' => $category, 'created_at' => now(), 'updated_at' => now(),
        ]);
    }

    public function test_the_seed_file_says_palestine_and_never_territories_or_the_excluded_name(): void
    {
        $raw = (string) file_get_contents(dirname(__DIR__, 2) . '/Database/Seeders/data/emojis.json');
        $rows = json_decode($raw, true);
        foreach ($rows as $row) {
            $this->assertDoesNotMatchRegularExpression('/territor|' . 'isra' . 'el|' . 'إسرا' . 'ئيل|الأراضي/iu', $row['name'] . ' ' . $row['name_en'], 'emoji ' . $row['id']);
        }
        $flag = collect($rows)->firstWhere('id', 482);
        $this->assertSame('files/emojis/flags/flag-palestine.webp', $flag['emoji']);
        $this->assertSame('Flag Palestine', $flag['name']);
        $this->assertSame('Flag Palestine', $flag['name_en']);
    }

    public function test_the_migration_renames_the_whole_old_value_only_and_can_run_twice(): void
    {
        $old = $this->row('Flag Palestinian Territories', 'Flag Palestinian Territories', 'files/emojis/flags/flag-palestinian-territories.webp');
        $custom = $this->row('My Palestinian Territories flag', 'Flag Palestinian Territories 2', 'files/emojis/flags/custom.webp');

        $this->migration()->up();
        $this->migration()->up();

        $row = DB::table('emojis')->find($old);
        $this->assertSame('Flag Palestine', $row->name);
        $this->assertSame('Flag Palestine', $row->name_en);
        $this->assertSame('files/emojis/flags/flag-palestinian-territories.webp', $row->emoji, 'the picture path is not touched');
        $kept = DB::table('emojis')->find($custom);
        $this->assertSame('My Palestinian Territories flag', $kept->name);
        $this->assertSame('Flag Palestinian Territories 2', $kept->name_en);
    }

    public function test_down_puts_back_only_the_seeded_row_482(): void
    {
        $this->seeded('files/emojis/flags/flag-palestine.webp');
        $admin = $this->row('Flag Palestine', 'Flag Palestine', 'files/emojis/flags/mine.webp');

        $this->migration()->down();

        $this->assertSame('Flag Palestinian Territories', DB::table('emojis')->find(482)->name);
        $this->assertSame('Flag Palestinian Territories', DB::table('emojis')->find(482)->name_en);
        $this->assertSame('Flag Palestine', DB::table('emojis')->find($admin)->name, 'an admin row with the same name stays');
    }

    private function picture(): object
    {
        return require dirname(__DIR__, 2) . '/Database/Migrations/2026_11_30_110000_rename_flag_palestine_picture_path.php';
    }

    private function seeded(string $path): void
    {
        DB::table('emojis')->where('id', 482)->delete();
        $id = $this->row('Flag Palestine', 'Flag Palestine', $path);
        DB::table('emojis')->where('id', $id)->update(['id' => 482]);
    }

    public function test_the_picture_path_of_row_482_follows_the_name_and_the_file_is_moved(): void
    {
        Storage::fake('public');
        Storage::disk('public')->put('files/emojis/flags/flag-palestinian-territories.webp', 'img');
        $this->seeded('files/emojis/flags/flag-palestinian-territories.webp');
        $other = $this->row('Other', 'Other', 'files/emojis/flags/flag-palestinian-territories.webp');

        $this->picture()->up();
        $this->picture()->up();

        $this->assertSame('files/emojis/flags/flag-palestine.webp', DB::table('emojis')->find(482)->emoji);
        Storage::disk('public')->assertExists('files/emojis/flags/flag-palestine.webp');
        Storage::disk('public')->assertMissing('files/emojis/flags/flag-palestinian-territories.webp');
        $this->assertSame('files/emojis/flags/flag-palestinian-territories.webp', DB::table('emojis')->find($other)->emoji, 'any other row is not touched');

        $this->picture()->down();
        $this->assertSame('files/emojis/flags/flag-palestinian-territories.webp', DB::table('emojis')->find(482)->emoji);
        Storage::disk('public')->assertExists('files/emojis/flags/flag-palestinian-territories.webp');
    }

    public function test_a_server_without_the_file_gets_the_path_and_no_file_is_made(): void
    {
        Storage::fake('public');
        $this->seeded('files/emojis/flags/flag-palestinian-territories.webp');

        $this->picture()->up();

        $this->assertSame('files/emojis/flags/flag-palestine.webp', DB::table('emojis')->find(482)->emoji);
        Storage::disk('public')->assertMissing('files/emojis/flags/flag-palestine.webp');
    }

    public function test_a_copy_that_throws_leaves_the_row_on_the_old_path_and_a_rerun_finishes_it(): void
    {
        Storage::fake('public');
        Storage::disk('public')->put('files/emojis/flags/flag-palestinian-territories.webp', 'img');
        $this->seeded('files/emojis/flags/flag-palestinian-territories.webp');

        $real = Storage::disk('public');
        $broken = \Mockery::mock($real)->makePartial();
        $broken->shouldReceive('copy')->once()->andThrow(new \RuntimeException('disk full'));
        Storage::set('public', $broken);

        try {
            $this->picture()->up();
            $this->fail('the copy error must reach the caller');
        } catch (\RuntimeException $e) {
            $this->assertSame('disk full', $e->getMessage());
        }
        $this->assertSame('files/emojis/flags/flag-palestinian-territories.webp', DB::table('emojis')->find(482)->emoji, 'the row stays on the old path');

        Storage::set('public', $real);
        $this->picture()->up();

        $this->assertSame('files/emojis/flags/flag-palestine.webp', DB::table('emojis')->find(482)->emoji);
        Storage::disk('public')->assertExists('files/emojis/flags/flag-palestine.webp');
        Storage::disk('public')->assertMissing('files/emojis/flags/flag-palestinian-territories.webp');
    }

    public function test_an_edited_path_of_row_482_is_left_alone(): void
    {
        Storage::fake('public');
        $this->seeded('files/emojis/flags/mine.webp');

        $this->picture()->up();

        $this->assertSame('files/emojis/flags/mine.webp', DB::table('emojis')->find(482)->emoji);
    }
}
