<?php
declare(strict_types=1);
namespace Chbp\Providers;
final class ManualProvider implements ExternalChannelProviderInterface {public function __construct(private array $rows){}public function name():string{return 'manual';}public function channels(array $options=[]):iterable{return $this->rows;}}
