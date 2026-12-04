<?php

declare(strict_types=1);

namespace Modules\Ranking\Support;

use App\Models\User;
use App\Support\NullRelations\NullRelation;
use Illuminate\Support\Facades\Schema;

/**
 * The decorations of a board row (the vip, the country, the medals) belong to other features. A relation the users model does
 * not have, or whose feature is not installed (the base's NullRelation), or whose table (or a column the board names) this install does not have, is not
 * loaded and reads as nothing: the board never fails because a feature is absent or its table differs. The columns the board names for each decoration are
 * NAMED below, and the eager load and the read of an unloaded relation both go by them.
 */
final class UserRelations
{
    /** the columns of each decoration's table that the board names (select / where): a table without one of them is not read */
    public const NAMED = [
        'UserVip' => ['id', 'user_id', 'expire', 'level', 'is_used'],
        'medals' => ['picked'],
        'country' => ['id', 'name', 'iso', 'flag'],
        'profile' => ['user_id', 'avatar', 'birthday'],
    ];

    /** @var array<string,bool> relation => it can be read on this install (per process) */
    private static array $can = [];

    /** @param  list<string>  $columns the columns of the feature's table the board names for this relation (checked as well as the table) */
    public static function available(string $relation, array $columns = []): bool
    {
        $memo = $relation . '|' . implode(',', $columns);
        if (! isset(self::$can[$memo])) {
            $user = new User();
            self::$can[$memo] = false;
            if ($user->isRelation($relation)) {
                $query = $user->{$relation}();
                $table = $query->getRelated()->getTable();
                self::$can[$memo] = ! $query instanceof NullRelation
                    && Schema::hasTable($table)
                    && ($columns === [] || Schema::hasColumns($table, $columns));
            }
        }

        return self::$can[$memo];
    }

    /** the relation's value (loaded, or read now for a user that was not hydrated by the board), null when the feature is absent */
    public static function get(User $user, string $relation): mixed
    {
        if ($user->relationLoaded($relation)) {
            return $user->getRelation($relation);
        }

        return self::available($relation, self::NAMED[$relation] ?? []) ? $user->{$relation} : null;
    }

    /**
     * A spec with columns ('profile:user_id,avatar') is loaded only when the table has them; a closure spec names its columns in $closureColumns.
     *
     * @param array<int|string, mixed> $relations eager-load specs ('UserVip:id,level', 'UserVip.OVip:id', 'medals' => fn)
     * @param array<string, list<string>> $closureColumns relation => the columns its closure names (select / where); by default the board's NAMED ones
     * @return array<int|string, mixed> the ones this install can load
     */
    public static function loadable(array $relations, ?array $closureColumns = null): array
    {
        $closureColumns ??= self::NAMED;
        $out = [];
        foreach ($relations as $key => $spec) {
            $name = is_string($key) ? $key : (string) $spec;
            [$head, $cols] = array_pad(explode(':', $name, 2), 2, '');
            $relation = explode('.', $head)[0];
            $columns = is_string($key)
                ? ($closureColumns[$relation] ?? [])
                : (str_contains($head, '.') ? [] : array_values(array_filter(array_map('trim', explode(',', $cols)))));
            if (self::available($relation, $columns)) {
                $out[$key] = $spec;
            }
        }

        return $out;
    }
}
