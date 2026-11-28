<?php
declare(strict_types=1);
namespace Chbp\Services\YouTube;

use PDOException;
use Throwable;

/** Details shown only after the current account has passed AdminAccess. */
final class AdminDiagnostic {
    public static function from(Throwable $error, #[\SensitiveParameter] array $config): array {
        $message = $error->getMessage();
        foreach ([
            $config['youtube']['api_key'] ?? '',
            $config['database']['password'] ?? '',
            $config['streaming']['heartbeat_token'] ?? '',
        ] as $secret) {
            if (is_string($secret) && $secret !== '') $message = str_replace($secret, '[masqué]', $message);
        }
        $message = preg_replace('/\b(api[_-]?key|password|token|secret)\b\s*[:=]\s*[^\s,;&]+/i', '$1=[masqué]', $message) ?? '[message illisible]';

        $file = str_replace('\\', '/', $error->getFile());
        $backend = str_replace('\\', '/', dirname(__DIR__, 3)).'/';
        $source = str_starts_with($file, $backend) ? substr($file, strlen($backend)) : basename($file);
        $details = [
            'type' => get_debug_type($error),
            'message' => $message,
            'source' => $source.':'.$error->getLine(),
        ];
        if ($error instanceof PDOException) {
            $details['sqlstate'] = (string)$error->getCode();
            $details['db_code'] = (string)(int)($error->errorInfo[1] ?? 0);
        }
        return $details;
    }
}
