<?php
declare(strict_types=1);
namespace Chbp\Providers;
interface ExternalChannelProviderInterface {public function name():string;public function channels(array $options=[]):iterable;}
