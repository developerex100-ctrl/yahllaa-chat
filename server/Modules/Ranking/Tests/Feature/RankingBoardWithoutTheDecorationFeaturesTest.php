<?php

namespace Modules\Ranking\Tests\Feature;

use App\Models\User;
use App\Support\NullRelations\NullRelation;
use Illuminate\Database\Eloquent\Model;
use Modules\Ranking\Repositories\RankingRepository;
use Modules\Ranking\Support\UserRelations;
use Tests\Feature\Regression\RegressionTestCase;

/**
 * The decorations of a board row (the medals, the vip, the profile, the country) belong to features a server may not have installed. A decoration whose
 * feature is not installed (the base's NullRelation), or whose table lacks a column the board names (`picked` for the medals), is not loaded and not read
 * in the ranking, and the row carries none of it: `Unknown column 'picked'` on `users` was a 500 on a server whose medals relation stood on such a table.
 */
final class RankingBoardWithoutTheDecorationFeaturesTest extends RegressionTestCase
{
    /** @var array<string, \Closure> */
    private array $resolvers = [];

    protected function setUp(): void
    {
        parent::setUp();
        $this->resolvers = (new \ReflectionProperty(Model::class, 'relationResolvers'))->getValue();
        $this->forgetWhatWasRead();
    }

    protected function tearDown(): void
    {
        (new \ReflectionProperty(Model::class, 'relationResolvers'))->setValue(null, $this->resolvers);
        $this->forgetWhatWasRead();
        parent::tearDown();
    }

    private function forgetWhatWasRead(): void
    {
        (new \ReflectionProperty(UserRelations::class, 'can'))->setValue(null, []);
    }

    /** the four decorations as a server without their features has them */
    private function featuresAbsent(): void
    {
        foreach (['medals' => true, 'UserVip' => false, 'profile' => false, 'country' => false] as $name => $many) {
            User::resolveRelationUsing($name, fn (User $m) => new NullRelation($m, $many));
        }
        $this->forgetWhatWasRead();
    }

    public function test_a_board_row_of_a_server_without_the_decoration_features_is_read_and_carries_none(): void
    {
        $user = $this->makeUser(['coin_balance' => 0, 'notification_id' => null]);
        $this->featuresAbsent();

        $rows = app(RankingRepository::class)->hydrateRanking([['member' => (string) $user->id, 'score' => 50.0]], 'user', 2);

        $this->assertCount(1, $rows);
        $loaded = $rows->first()->user;
        $this->assertSame($user->id, $loaded->id);
        foreach (['medals', 'UserVip', 'profile', 'country'] as $name) {
            $this->assertFalse($loaded->relationLoaded($name), "{$name} is not loaded: its feature is not here");
            $this->assertFalse(UserRelations::available($name), $name);
        }
        $this->assertNull(UserRelations::get($loaded, 'UserVip'));
    }

    public function test_a_relation_whose_table_lacks_a_column_the_board_names_is_not_loaded(): void
    {
        $this->forgetWhatWasRead();
        if (! UserRelations::available('profile')) {
            $this->markTestSkipped('needs the profile feature');
        }

        $this->assertSame(['profile:user_id'], array_values(UserRelations::loadable(['profile:user_id'])), 'a column that is there');
        $this->assertSame([], UserRelations::loadable(['profile:user_id,no_such_column_here']), 'a column that is not');
        $this->assertSame([], UserRelations::loadable(['medals' => fn () => null], ['medals' => ['no_such_column_here']]), 'a closure that names a column the table lacks');
    }

    /**
     * The developer's report: `Unknown column 'picked'` from `select * from (select *, row_number() over (partition by users.id) ... from users where 1 = 0 and users.id in (1) and picked = 1) ...`.
     * A REAL medals relation (not a NullRelation) whose table has no `picked` column: the board must not ask it for `picked`.
     */
    public function test_a_medals_relation_whose_table_has_no_picked_column_does_not_break_the_board_row(): void
    {
        $user = $this->makeUser(['coin_balance' => 0, 'notification_id' => null]);
        // a medals relation standing on the users table, as on that server: its table has no `picked`
        User::resolveRelationUsing('medals', fn (User $m) => $m->hasMany(User::class, 'id'));
        $this->forgetWhatWasRead();
        $this->assertFalse(\Illuminate\Support\Facades\Schema::hasColumn('users', 'picked'));

        $rows = app(RankingRepository::class)->hydrateRanking([['member' => (string) $user->id, 'score' => 50.0]], 'user', 2);

        $this->assertCount(1, $rows, 'the row is read, no Unknown column');
        $this->assertFalse($rows->first()->user->relationLoaded('medals'), 'the relation whose table lacks picked is not loaded');
        $this->assertFalse(UserRelations::available('medals', ['picked']));
    }

    /** the read of a decoration that was not loaded goes by the same columns: a lazy load must not answer users rows as if they were medals */
    public function test_reading_an_unloaded_decoration_whose_table_lacks_a_named_column_answers_nothing(): void
    {
        $user = $this->makeUser(['coin_balance' => 0, 'notification_id' => null]);
        User::resolveRelationUsing('medals', fn (User $m) => $m->hasMany(User::class, 'id'));
        $this->forgetWhatWasRead();

        $this->assertFalse($user->relationLoaded('medals'));
        $this->assertNull(UserRelations::get($user, 'medals'), 'not read: its table has no picked');
        $this->assertFalse($user->relationLoaded('medals'), 'and not lazy-loaded either');
    }
}
