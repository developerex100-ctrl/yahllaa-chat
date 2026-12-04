<?php

declare(strict_types=1);

namespace Modules\PaymentGateways\Tests\Feature;

use App\Models\User;
use App\Support\NullRelations\NullRelation;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\DB;
use Modules\PaymentGateways\Entities\ShippingAgency;
use Modules\PaymentGateways\Support\ChargingAgents;
use Symfony\Component\Process\Process;
use Tests\TestCase;

/**
 * `docker build` boots the app with no database at all: the provider of the charging agents must not ask the schema while it boots
 * (it did, `ChargingAgents::available()` -> `hasTable('agencies')`, and the image build died). It registers the two relations of the
 * user always, and the choice (the agent row, or the "nothing related" twin of Config/null_relations.php) is made when one is used.
 */
final class ChargingAgentsBootAsksNoDatabaseTest extends TestCase
{
    use DatabaseTransactions;

    protected function tearDown(): void
    {
        ChargingAgents::force(null);
        parent::tearDown();
    }

    public function test_the_app_boots_when_the_database_refuses_the_connection(): void
    {
        $p = new Process([PHP_BINARY, base_path('artisan'), 'env'], base_path(), [
            'APP_ENV' => 'testing',
            'DB_HOST' => '127.0.0.1',
            'DB_PORT' => '1',
            'DB_URL' => '',
            'DATABASE_URL' => '',
            'CACHE_DRIVER' => 'array',
            'CACHE_STORE' => 'array',
            'SESSION_DRIVER' => 'array',
            'QUEUE_CONNECTION' => 'sync',
        ], null, 300);
        $p->setInput('');
        $p->run();

        $out = $p->getOutput() . $p->getErrorOutput();
        $this->assertSame(0, $p->getExitCode(), 'boot with a refusing database died: ' . substr($out, -1500));
        $this->assertStringNotContainsString('SQLSTATE', $out);
    }

    public function test_both_relations_are_registered_and_answer_the_agent_row_when_the_table_exists(): void
    {
        ChargingAgents::force(true);
        $user = new User;

        foreach (['shippingAgency', 'hasShippingAgencyV2'] as $relation) {
            $this->assertTrue($user->isRelation($relation), $relation . ' is not registered');
            $rel = $user->{$relation}();
            $this->assertNotInstanceOf(NullRelation::class, $rel);
            $this->assertSame(ShippingAgency::class, get_class($rel->getRelated()));
            $this->assertSame('app_owner_id', $rel->getForeignKeyName());
        }
    }

    public function test_both_relations_are_the_nothing_related_twin_when_there_is_no_agencies_table_and_ask_no_query(): void
    {
        ChargingAgents::force(false);
        $user = new User;
        $user->id = 987654;
        $sql = [];
        DB::listen(function ($q) use (&$sql): void {
            $sql[] = $q->sql;
        });

        foreach (['shippingAgency', 'hasShippingAgencyV2'] as $relation) {
            $this->assertInstanceOf(NullRelation::class, $user->{$relation}(), $relation);
            $this->assertNull($user->{$relation}, $relation);
        }
        $this->assertSame([], array_values(array_filter($sql, fn (string $s): bool => str_contains($s, 'agencies'))));
    }
}
