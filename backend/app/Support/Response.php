<?php
declare(strict_types=1);
namespace Chbp\Support;

final class Response {
    public static function json(mixed $data, int $status = 200, array $meta = []): never {
        http_response_code($status); header('Content-Type: application/json; charset=utf-8');
        echo json_encode(['success' => $status < 400, 'data' => $data, 'meta' => (object)$meta, 'error' => null], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_INVALID_UTF8_SUBSTITUTE); exit;
    }
    public static function error(string $code, string $message, int $status): never {
        http_response_code($status); header('Content-Type: application/json; charset=utf-8');
        echo json_encode(['success' => false, 'data' => null, 'meta' => (object)[], 'error' => ['code' => $code, 'message' => $message]], JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE); exit;
    }
    public static function view(string $file, array $data = [], int $status = 200): never {
        http_response_code($status); extract($data, EXTR_SKIP); require dirname(__DIR__) . '/Views/' . $file . '.php'; exit;
    }
}
