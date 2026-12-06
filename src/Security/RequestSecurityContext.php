<?php
declare(strict_types=1);

namespace FitControl\\Security;

final class RequestSecurityContext
{
    /**
     * Detects HTTPS directly or through an explicitly trusted reverse proxy.
     *
     * TRUSTED_PROXY_IPS contains exact IP addresses of the immediate proxies
     * that connect to PHP. Forwarded headers from every other peer are ignored.
     *
     * @param array<string, mixed> $server
     */
    public static function isHttps(array $server, ?string $trustedProxyIps = null): bool
    {
        $https = $server['HTTPS'] ?? null;
        if (is_string($https) || is_int($https)) {
            $https = strtolower(trim((string) $https));
            if (in_array($https, ['on', '1', 'https'], true)) {
                return true;
            }
        }

        $remoteAddress = $server['REMOTE_ADDR'] ?? null;
        $forwardedProto = $server['HTTP_X_FORWARDED_PROTO'] ?? null;

        if (
            !is_string($remoteAddress)
            || filter_var($remoteAddress, FILTER_VALIDATE_IP) === false
            || !is_string($trustedProxyIps)
            || trim($trustedProxyIps) === ''
            || !is_string($forwardedProto)
        ) {
            return false;
        }

        $trustedAddresses = array_values(array_filter(
            array_map('trim', explode(',', $trustedProxyIps)),
            static fn (string $address): bool => filter_var($address, FILTER_VALIDATE_IP) !== false
        ));

        if (!in_array($remoteAddress, $trustedAddresses, true)) {
            return false;
        }

        // Accept a single, canonical protocol value only. A proxy must overwrite
        // the incoming header instead of appending client-supplied values.
        return strtolower(trim($forwardedProto)) === 'https';
    }
}
