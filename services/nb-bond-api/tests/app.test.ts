import type { AddressInfo } from 'node:net';
import type { Server } from 'node:http';

jest.mock('../src/auth', () => ({
  authMiddleware: (_req: unknown, _res: unknown, next: () => void) => next(),
  requireAnyRole: () => (_req: unknown, _res: unknown, next: () => void) => next(),
  isOperatorRequest: () => true,
  authMode: 'none',
  operatorRoles: ['Sandbox.Operator'],
  recognizedRoles: ['Sandbox.Operator', 'Sandbox.Tester'],
}));

jest.mock('../src/chain', () => ({
  ...jest.requireActual('../src/chain'),
  provider: { getBalance: () => Promise.resolve(0n) },
  getWnok: () => Promise.reject(new Error('no chain in this test')),
}));

import { createApp } from '../src/app';
import { openDatabase, type IngestionDatabase } from '../src/ingestion-db';

describe('createApp', () => {
  const db = openDatabase({ dbPath: ':memory:', readonly: false }) as IngestionDatabase & {
    close: () => void;
  };
  let server: Server;
  let baseUrl: string;

  beforeAll(async () => {
    const app = createApp({ historyDb: db, biddersDb: db });
    server = await new Promise<Server>((resolve) => {
      const listening = app.listen(0, '127.0.0.1', () => resolve(listening));
    });
    const address = server.address() as AddressInfo;
    baseUrl = `http://127.0.0.1:${address.port}`;
  });

  afterAll(async () => {
    await new Promise<void>((resolve, reject) => {
      server.close((err) => (err ? reject(err) : resolve()));
    });
    db.close();
  });

  it('serves the generated contract without starting the configured process listener', async () => {
    const response = await fetch(`${baseUrl}/v1/openapi.json`);
    expect(response.status).toBe(200);
    const document = (await response.json()) as { info: { version: string } };
    expect(document.info.version).toBe('1.0.0');
  });

  // The values come from helmet's defaults. A helmet update that changes one of
  // them fails here instead of passing unnoticed.
  it('sends the security response headers', async () => {
    const response = await fetch(`${baseUrl}/v1/openapi.json`);
    const expected = {
      'content-security-policy':
        "default-src 'self';base-uri 'self';font-src 'self' https: data:;form-action 'self';" +
        "frame-ancestors 'self';img-src 'self' data:;object-src 'none';script-src 'self';" +
        "script-src-attr 'none';style-src 'self' https: 'unsafe-inline';upgrade-insecure-requests",
      'cross-origin-opener-policy': 'same-origin',
      'cross-origin-resource-policy': 'same-origin',
      'origin-agent-cluster': '?1',
      'referrer-policy': 'no-referrer',
      'strict-transport-security': 'max-age=31536000; includeSubDomains',
      'x-content-type-options': 'nosniff',
      'x-dns-prefetch-control': 'off',
      'x-download-options': 'noopen',
      'x-frame-options': 'SAMEORIGIN',
      'x-permitted-cross-domain-policies': 'none',
      'x-xss-protection': '0',
    };
    for (const [name, value] of Object.entries(expected)) {
      expect([name, response.headers.get(name)]).toEqual([name, value]);
    }
    expect(response.headers.has('x-powered-by')).toBe(false);
  });

  it('applies boundary validation before feature orchestration', async () => {
    const response = await fetch(`${baseUrl}/v1/auctions/not-a-bytes32`);
    expect(response.status).toBe(400);
    expect(await response.json()).toMatchObject({
      title: 'Validation failed',
      status: 400,
    });
  });

  const postBidder = (body: string) =>
    fetch(`${baseUrl}/v1/bidders`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body,
    });

  it.each([
    ['malformed JSON', '{"name":', 400, 'Bad Request'],
    [
      'a body over the limit',
      JSON.stringify({ name: 'x'.repeat(102_400) }),
      413,
      'Payload Too Large',
    ],
  ])('answers %s with a problem response', async (_case, body, status, title) => {
    const response = await postBidder(body);
    expect(response.status).toBe(status);
    expect(await response.json()).toMatchObject({ title, status, instance: '/v1/bidders' });
  });

  it('still accepts a readable body', async () => {
    const response = await postBidder(JSON.stringify({ name: 'Body parser test' }));
    expect(response.status).toBe(200);
    expect(await response.json()).toMatchObject({ name: 'Body parser test' });
  });
});
