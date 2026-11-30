<?php
declare(strict_types=1);
namespace Chbp\Services;

/** Short lived, replay and action scoped capability. The signing key stays on the server. */
final class GuestMediaGrant {
    private string $key;
    public function __construct(string $hexKey) {
        if (!preg_match('/^[a-f0-9]{64}$/iD', $hexKey)) throw new \InvalidArgumentException('GUEST_KEY_NOT_CONFIGURED');
        $this->key = hash_hmac('sha256', 'smartdtm-guest-media-v1', hex2bin($hexKey), true);
    }
    public function issue(int $tenant, int $replay, bool $download, int $ttl = 43200): array {
        if ($tenant < 1 || $replay < 1) throw new \InvalidArgumentException('INVALID_GRANT_SCOPE');
        $expiry = time() + $ttl;
        $payload = pack('NNNC', $tenant, $replay, $expiry, $download ? 2 : 1).random_bytes(8);
        $token = bin2hex($payload.hash_hmac('sha256', $payload, $this->key, true));
        return ['access_token'=>$token, 'token_type'=>'Bearer', 'expires_at'=>gmdate('Y-m-d\TH:i:s\Z', $expiry)];
    }
    public function permits(string $token, int $tenant, int $replay, bool $download): bool {
        if (!preg_match('/^[a-f0-9]{106}$/D', $token)) return false;
        $raw = hex2bin($token);
        $payload = substr($raw, 0, 21);
        if (!hash_equals(hash_hmac('sha256', $payload, $this->key, true), substr($raw, 21))) return false;
        $scope = unpack('Ntenant/Nreplay/Nexpiry/Caction', substr($payload, 0, 13));
        return $scope['tenant'] === $tenant && $scope['replay'] === $replay &&
            $scope['expiry'] >= time() && $scope['action'] === ($download ? 2 : 1);
    }
}
