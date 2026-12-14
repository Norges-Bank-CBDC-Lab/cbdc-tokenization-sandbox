import type { Server } from 'node:http';
import type { AddressInfo } from 'node:net';

jest.mock('../src/auth', () => ({
  authMiddleware: (_req: unknown, _res: unknown, next: () => void) => next(),
  requireAnyRole: () => (_req: unknown, _res: unknown, next: () => void) => next(),
  isOperatorRequest: () => true,
  authMode: 'none',
  operatorRoles: ['Sandbox.Operator'],
  recognizedRoles: ['Sandbox.Operator', 'Sandbox.Tester'],
}));

import { createApp } from '../src/app';
import { parseClientAddress } from '../src/client-address';
import { openDatabase, type IngestionDatabase } from '../src/ingestion-db';

const LIMIT = 3;

describe('rate limit client identity', () => {
  const db = openDatabase({ dbPath: ':memory:', readonly: false }) as IngestionDatabase & {
    close: () => void;
  };
  const servers: Server[] = [];

  /** A fresh app (and so fresh buckets) with a small limit. */
  async function start(trustProxyHops: number): Promise<(forwardedFor: string) => Promise<number>> {
    const app = createApp({
      historyDb: db,
      biddersDb: db,
      trustProxyHops,
      rateLimitPerMinute: LIMIT,
    });
    const server = await new Promise<Server>((resolve) => {
      const listening = app.listen(0, '127.0.0.1', () => resolve(listening));
    });
    servers.push(server);
    const { port } = server.address() as AddressInfo;
    return async (forwardedFor) => {
      const response = await fetch(`http://127.0.0.1:${port}/v1/openapi.json`, {
        headers: { 'X-Forwarded-For': forwardedFor },
      });
      await response.arrayBuffer();
      return response.status;
    };
  }

  async function exhaust(request: (forwardedFor: string) => Promise<number>, forwardedFor: string) {
    for (let i = 0; i < LIMIT; i += 1) expect(await request(forwardedFor)).toBe(200);
  }

  afterAll(async () => {
    await Promise.all(
      servers.map(
        (server) =>
          new Promise<void>((resolve, reject) => {
            server.close((err) => (err ? reject(err) : resolve()));
          }),
      ),
    );
    db.close();
  });

  it('shares one bucket across X-Forwarded-For values when no proxy is trusted', async () => {
    // The library reports this setup (a forwarded header, no trusted proxy) once.
    const reported = jest.spyOn(console, 'error').mockImplementation(() => undefined);
    const request = await start(0);

    await exhaust(request, '203.0.113.1');

    expect(await request('203.0.113.2')).toBe(429);
    expect(reported).toHaveBeenCalledWith(
      expect.objectContaining({ code: 'ERR_ERL_UNEXPECTED_X_FORWARDED_FOR' }),
    );
    reported.mockRestore();
  });

  it('counts each client separately behind one trusted proxy', async () => {
    const reported = jest.spyOn(console, 'error');
    const warned = jest.spyOn(console, 'warn');
    const request = await start(1);

    await exhaust(request, '203.0.113.1');

    expect(await request('203.0.113.1')).toBe(429);
    await exhaust(request, '203.0.113.2');
    expect(reported).not.toHaveBeenCalled();
    expect(warned).not.toHaveBeenCalled();
    reported.mockRestore();
    warned.mockRestore();
  });

  it('ignores entries a client prepends to X-Forwarded-For', async () => {
    const request = await start(1);

    await exhaust(request, '203.0.113.1');

    // The proxy appends the real client last; anything before it is client input.
    expect(await request('198.51.100.7, 203.0.113.1')).toBe(429);
    expect(await request('198.51.100.8, 203.0.113.1')).toBe(429);
  });

  it('skips the inner proxy when two are trusted', async () => {
    const request = await start(2);

    await exhaust(request, '203.0.113.1, 192.0.2.10');

    expect(await request('198.51.100.7, 203.0.113.1, 192.0.2.10')).toBe(429);
    expect(await request('203.0.113.2, 192.0.2.10')).toBe(200);
  });

  it('does not give one client a new bucket per source port', async () => {
    const request = await start(1);

    for (let port = 50000; port < 50000 + LIMIT; port += 1) {
      expect(await request(`203.0.113.1:${port}`)).toBe(200);
    }

    expect(await request('203.0.113.1:60000')).toBe(429);
    expect(await request('203.0.113.1')).toBe(429);
  });

  it('keeps unreadable forwarded addresses in one shared bucket', async () => {
    const request = await start(1);

    for (let i = 0; i < LIMIT; i += 1) expect(await request(`not-an-address-${i}`)).toBe(200);

    expect(await request('another-value')).toBe(429);
  });
});

describe('parseClientAddress', () => {
  it.each([
    ['203.0.113.1', '203.0.113.1'],
    ['203.0.113.1:5678', '203.0.113.1'],
    ['2001:db8::1', '2001:db8::1'],
    ['[2001:db8::1]', '2001:db8::1'],
    ['[2001:db8::1]:5678', '2001:db8::1'],
    ['', undefined],
    ['unknown', undefined],
    ['203.0.113.1:port', undefined],
    ['example.test:80', undefined],
  ])('reads %p as %p', (value, expected) => {
    expect(parseClientAddress(value)).toBe(expected);
  });
});
