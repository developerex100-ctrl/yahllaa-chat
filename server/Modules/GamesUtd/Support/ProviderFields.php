<?php

declare(strict_types=1);

namespace Modules\GamesUtd\Support;

/**
 * The names the games provider (LeaderCC) puts on the wire. They are the provider's, not ours, so they are written once here and the
 * rest of the code asks for them by our own name. SESSION_REF is the provider's reference of the session a callback belongs to; it is part
 * of the string the provider signs, so its name and its place in the signature cannot change on our side.
 */
final class ProviderFields
{
    public const SESSION_REF = 'roomId';
}
