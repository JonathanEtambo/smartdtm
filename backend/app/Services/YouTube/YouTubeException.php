<?php
declare(strict_types=1);
namespace Chbp\Services\YouTube;

final class YouTubeException extends \RuntimeException {
    public function __construct(public readonly string $reason, public readonly int $httpStatus = 503) {
        parent::__construct($reason);
    }
}
