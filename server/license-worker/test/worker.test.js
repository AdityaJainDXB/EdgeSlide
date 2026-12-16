import test from 'node:test';
import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import worker, { whopVerify } from '../src/worker.js';
import { mintKey, base32 } from '../src/key.js';

const SEED = '11'.repeat(32);
const SECRET = 'whop-test-secret';

function memoryKV() {
  const m = new Map();
  return { get: async (k) => m.get(k) ?? null, put: async (k, v) => { m.set(k, v); }, _m: m };
}

function signed(body, { secret = SECRET, ts = Math.floor(Date.now() / 1000), id = 'msg_1' } = {}) {
  const raw = JSON.stringify(body);
  const sig = createHmac('sha256', secret).update(`${id}.${ts}.${raw}`).digest('base64');
  return new Request('https://w.example/whop-webhook', {
    method: 'POST', body: raw,
    headers: { 'webhook-id': id, 'webhook-timestamp': String(ts), 'webhook-signature': `v1,${sig}` },
  });
}

const env = () => ({ KV: memoryKV(), SIGNING_KEY: SEED, WHOP_WEBHOOK_SECRET: SECRET, WHOP_PLAN_PRO: 'plan_pro', EMAIL_PEPPER: 'p', MAIL_LOG: [] });
const payment = (over = {}) => ({ type: 'payment.succeeded', data: { id: 'pay_123', status: 'paid', plan_id: 'plan_pro', user: { email: 'buyer@example.com' }, ...over } });

test('base32 matches the Crockford alphabet used by the app', () => {
  assert.equal(base32(new Uint8Array([0xff])), 'ZW');
});

test('minted keys have the expected shape', async () => {
  const { key, keyId } = await mintKey(SEED, 'pro');
  assert.match(key, /^EDGE-PRO-([0-9A-Z]{6}-)+[0-9A-Z]{1,6}$/);
  assert.match(keyId, /^[0-9a-f]{16}$/);
  assert.match((await mintKey(SEED, 'admin')).key, /^EDGE-ADM-/);
});

test('whopVerify accepts a good signature and rejects bad, stale and missing ones', async () => {
  const req = signed({ a: 1 });
  assert.equal(await whopVerify(SECRET, req.headers, JSON.stringify({ a: 1 })), true);
  assert.equal(await whopVerify('other', req.headers, JSON.stringify({ a: 1 })), false);
  assert.equal(await whopVerify(SECRET, req.headers, JSON.stringify({ a: 2 })), false);
  const stale = signed({ a: 1 }, { ts: Math.floor(Date.now() / 1000) - 3600 });
  assert.equal(await whopVerify(SECRET, stale.headers, JSON.stringify({ a: 1 })), false);
  assert.equal(await whopVerify(SECRET, new Headers(), '{}'), false);
});

test('a payment sends one key, and a retried webhook does not send a second', async () => {
  const e = env();
  const first = await worker.fetch(signed(payment()), e);
  assert.equal((await first.json()).key, 'sent');
  assert.equal(e.MAIL_LOG.length, 1);
  assert.match(e.MAIL_LOG[0].text, /EDGE-PRO-/);
  assert.equal(e.MAIL_LOG[0].to, 'buyer@example.com');
  const again = await worker.fetch(signed(payment()), e);
  assert.equal((await again.json()).again, true);
  assert.equal(e.MAIL_LOG.length, 1);
});

test('a forged webhook is refused and sends nothing', async () => {
  const e = env();
  const res = await worker.fetch(signed(payment(), { secret: 'wrong' }), e);
  assert.equal(res.status, 401);
  assert.equal(e.MAIL_LOG.length, 0);
});

test('a payment for a different plan is ignored', async () => {
  const e = env();
  const res = await worker.fetch(signed(payment({ plan_id: 'plan_other' })), e);
  assert.equal((await res.json()).ignored, 'not an EdgeSlide plan');
  assert.equal(e.MAIL_LOG.length, 0);
});

test('recover re-sends the key only to the address that bought it, and answers the same either way', async () => {
  const e = env();
  await worker.fetch(signed(payment()), e);
  e.MAIL_LOG.length = 0;
  const ask = (email) => worker.fetch(new Request('https://w.example/recover', { method: 'POST', body: JSON.stringify({ email }) }), e);
  const hit = await (await ask('Buyer@Example.com')).json();
  const miss = await (await ask('stranger@example.com')).json();
  assert.deepEqual(hit, miss);
  assert.equal(e.MAIL_LOG.length, 1);
  assert.equal(e.MAIL_LOG[0].to, 'Buyer@Example.com');
});

test('a refunded payment stops being recoverable', async () => {
  const e = env();
  await worker.fetch(signed(payment()), e);
  await worker.fetch(signed({ type: 'refund.created', data: { id: 'ref_1', payment_id: 'pay_123' } }), e);
  e.MAIL_LOG.length = 0;
  await worker.fetch(new Request('https://w.example/recover', { method: 'POST', body: JSON.stringify({ email: 'buyer@example.com' }) }), e);
  assert.equal(e.MAIL_LOG.length, 0);
});

test('recover is rate limited', async () => {
  const e = env();
  let last;
  for (let i = 0; i < 6; i++) last = await worker.fetch(new Request('https://w.example/recover', { method: 'POST', body: JSON.stringify({ email: 'a@b.co' }) }), e);
  assert.equal(last.status, 429);
});

test('check: a sold key is fine on 3 Macs, refused on a 4th, and a refund turns it off', async () => {
  const e = env();
  await worker.fetch(signed(payment()), e);
  const keyId = [...e.KV._m.keys()].find((k) => k.startsWith('key:')).slice(4);
  const ask = (device) => worker.fetch(new Request('https://w.example/check', { method: 'POST', body: JSON.stringify({ keyId, device }) }), e).then((r) => r.json());
  for (const d of ['aaaaaaaa-aaaa-aaaa', 'bbbbbbbb-bbbb-bbbb', 'cccccccc-cccc-cccc']) assert.equal((await ask(d)).ok, true);
  assert.equal((await ask('aaaaaaaa-aaaa-aaaa')).ok, true);          // a Mac it already knows
  assert.deepEqual(await ask('dddddddd-dddd-dddd'), { ok: false, reason: 'devices' });
  await worker.fetch(signed({ type: 'refund.created', data: { id: 'ref_1', payment_id: 'pay_123' } }), e);
  assert.deepEqual(await ask('aaaaaaaa-aaaa-aaaa'), { ok: false, reason: 'refunded' });
});

test('check: a key the worker never sold is fine', async () => {
  const e = env();
  const r = await worker.fetch(new Request('https://w.example/check', { method: 'POST', body: JSON.stringify({ keyId: '0123456789abcdef', device: 'eeeeeeee-eeee-eeee' }) }), e);
  assert.deepEqual(await r.json(), { ok: true, known: false });
});

test('claim: the payment id returns the key, a refund or a stranger gets nothing', async () => {
  const e = env();
  await worker.fetch(signed(payment()), e);
  const ask = (payId) => worker.fetch(new Request('https://w.example/claim', { method: 'POST', body: JSON.stringify({ payId }) }), e);
  const ok = await (await ask('pay_123')).json();
  assert.match(ok.key, /^EDGE-PRO-/);
  assert.equal((await ask('pay_999')).status, 404);
  await worker.fetch(signed({ type: 'refund.created', data: { id: 'ref_1', payment_id: 'pay_123' } }), e);
  assert.equal((await ask('pay_123')).status, 404);
});
