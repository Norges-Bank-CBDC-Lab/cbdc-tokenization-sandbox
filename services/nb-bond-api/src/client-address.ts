/**
 * Rate-limit key for requests that arrive through trusted reverse proxies.
 *
 * Used only when TRUST_PROXY_HOPS is above 0. Express then takes `req.ip` from
 * `X-Forwarded-For`, and some proxies write that entry as `address:port`. The
 * port changes with every connection, so keying on the raw value would give one
 * client a fresh bucket each time it reconnects. Kept in its own module so the
 * parsing is testable without building the application.
 */
import { isIP } from 'node:net';

import type { Request } from 'express';
import { ipKeyGenerator } from 'express-rate-limit';

import { logger } from './logger';

/**
 * The IP address inside a forwarded entry (`1.2.3.4`, `1.2.3.4:5678`,
 * `2001:db8::1`, `[2001:db8::1]:5678`), or undefined when there is none.
 */
export function parseClientAddress(value: string): string | undefined {
  if (isIP(value)) return value;
  const bracketed = /^\[([^\]]+)\](?::\d+)?$/.exec(value);
  if (bracketed) return isIP(bracketed[1]) === 6 ? bracketed[1] : undefined;
  const ipv4WithPort = /^([^:]+):\d+$/.exec(value);
  if (ipv4WithPort) return isIP(ipv4WithPort[1]) === 4 ? ipv4WithPort[1] : undefined;
  return undefined;
}

/** Build a key generator that warns once about an unusable forwarded address. */
export function createProxiedClientKeyGenerator(): (req: Request) => string {
  let warned = false;
  return (req) => {
    const address = parseClientAddress(req.ip ?? '');
    // ipKeyGenerator groups IPv6 clients by subnet, as the library's default does.
    if (address) return ipKeyGenerator(address);
    if (!warned) {
      warned = true;
      logger.warn(
        'rate limit: the forwarded client address is not an IP address; ' +
          'counting such requests against the connecting address instead. Check TRUST_PROXY_HOPS ' +
          'and the X-Forwarded-For header the proxy sends.',
      );
    }
    // Fail towards a shared bucket, never towards an unlimited one.
    return ipKeyGenerator(req.socket.remoteAddress ?? '');
  };
}
