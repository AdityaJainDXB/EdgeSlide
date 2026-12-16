// EdgeSlide licence worker (Cloudflare Workers).
//   POST /whop-webhook  Whop says a payment succeeded (or was refunded). One payment makes one signed key, emailed to the buyer.
//   POST /recover       "Lost my key?" Sends the key for that email address to that same address. Never returns it in the response.
//   POST /claim         The buyer gives the Whop payment id and gets the key back on the page (no email needed)
//   POST /check         The app's daily check: refunded? too many Macs? (key id and a random Mac id only)
//   GET  /health        Ok.
// Secrets (set with `npx wrangler secret put NAME`, never in this file or wrangler.toml):
//   SIGNING_KEY          the Ed25519 private key, 64 hex characters (its public half is in Sources/EdgeSlide/License.swift)
//   WHOP_WEBHOOK_SECRET  Whop's signing secret for the webhook that points at /whop-webhook
//   EMAIL_PEPPER         any long random string; emails are only stored as a salted hash
//   MAIL_API_KEY         the key for the mail service (Brevo or Resend)
// Plain settings live in wrangler.toml [vars]: WHOP_PLAN_PRO, MAIL_FROM, MAIL_PROVIDER, SITE_URL, ALLOWED_ORIGIN.
import { mintKey } from './key.js';

const enc = new TextEncoder();

class HTTPError extends Error {
  constructor(status, message) { super(message); this.status = status; }
}

const json = (body, status = 200, extra = {}) =>
  new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json', 'cache-control': 'no-store', ...extra } });

const pick = (o, ...paths) => {
  for (const p of paths) {
    let v = o;
    for (const k of p.split('.')) v = v == null ? v : v[k];
    if (v != null && v !== '') return v;
  }
  return null;
};

const validEmail = (e) => typeof e === 'string' && e.length <= 254 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(e);

async function sha256(text) {
  const d = new Uint8Array(await crypto.subtle.digest('SHA-256', enc.encode(text)));
  return [...d].map((b) => b.toString(16).padStart(2, '0')).join('');
}

async function readBounded(request, max) {
  const reader = request.body?.getReader();
  if (!reader) return '';
  const chunks = []; let total = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.length;
    if (total > max) throw new HTTPError(413, 'Too large');
    chunks.push(value);
  }
  const all = new Uint8Array(total); let at = 0;
  for (const c of chunks) { all.set(c, at); at += c.length; }
  return new TextDecoder().decode(all);
}

/** Whop signs webhooks the Standard Webhooks way: HMAC-SHA256 over `id.timestamp.body`, base64, in `webhook-signature: v1,<sig>`. */
export async function whopVerify(secret, headers, raw, now = Date.now()) {
  if (!secret) return false;
  const id = headers.get('webhook-id'), ts = headers.get('webhook-timestamp'), sig = headers.get('webhook-signature');
  if (!id || !ts || !sig || !/^\d{9,12}$/.test(ts) || Math.abs(now / 1000 - Number(ts)) > 300) return false;
  const k = await crypto.subtle.importKey('raw', enc.encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  const mac = new Uint8Array(await crypto.subtle.sign('HMAC', k, enc.encode(`${id}.${ts}.${raw}`)));
  let b = ''; for (const c of mac) b += String.fromCharCode(c);
  const want = btoa(b);
  let ok = false;
  for (const part of sig.split(' ')) {
    const [v, got] = part.split(',');
    if (v !== 'v1' || !got || got.length !== want.length) continue;
    let d = 0; for (let i = 0; i < want.length; i++) d |= want.charCodeAt(i) ^ got.charCodeAt(i);      // constant time
    if (d === 0) ok = true;
  }
  return ok;
}

const emailHash = (env, email) => sha256(`${env.EMAIL_PEPPER || ''}|${email.trim().toLowerCase()}`);

async function getJSON(env, key) {
  const v = await env.KV.get(key);
  try { return v ? JSON.parse(v) : null; } catch { return null; }
}
const putJSON = (env, key, value, ttl) => env.KV.put(key, JSON.stringify(value), ttl ? { expirationTtl: ttl } : undefined);

const escHtml = (t) => String(t).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

async function sendMail(env, to, subject, text, html) {
  if (env.MAIL_LOG) { env.MAIL_LOG.push({ to, subject, text, html }); return true; }        // tests
  if (!env.MAIL_API_KEY || !env.MAIL_FROM) return false;
  let r;
  if (env.MAIL_PROVIDER === 'resend') {
    r = await fetch('https://api.resend.com/emails', {
      method: 'POST', headers: { Authorization: `Bearer ${env.MAIL_API_KEY}`, 'content-type': 'application/json' },
      body: JSON.stringify({ from: env.MAIL_FROM, to: [to], subject, text, html }),
    });
  } else {
    r = await fetch('https://api.brevo.com/v3/smtp/email', {
      method: 'POST', headers: { 'api-key': env.MAIL_API_KEY, 'content-type': 'application/json' },
      body: JSON.stringify({ sender: { email: env.MAIL_FROM, name: 'EdgeSlide' }, to: [{ email: to }], subject, textContent: text, htmlContent: html }),
    });
  }
  if (!r.ok) console.error('Email not sent', env.MAIL_PROVIDER || 'brevo', r.status, (await r.text()).slice(0, 300));
  return r.ok;
}

function keyMail(env, key, again) {
  const site = env.SITE_URL || 'https://adityajaindxb.github.io/EdgeSlide/';
  const subject = again ? 'Your EdgeSlide Pro key (again)' : 'Your EdgeSlide Pro key';
  const text = [
    again ? 'Here is your EdgeSlide Pro key again.' : 'Thank you for buying EdgeSlide Pro.',
    '', key, '',
    'Open EdgeSlide, go to the Pro tab, paste the key and press Activate.',
    'It is yours for good and works on up to 3 of your Macs. No subscription.',
    '', `Lost it again? ${site}pro.html#recover`,
  ].join('\n');
  const html = `<div style="font:16px/1.55 -apple-system,Helvetica,Arial,sans-serif;max-width:520px;margin:auto;padding:28px;background:#0b0a12;color:#f3f1f8;border-radius:16px">
<h2 style="margin:0 0 6px;font-weight:600">${again ? 'Your key, again' : 'Thank you for buying EdgeSlide Pro'}</h2>
<p style="color:#a7a2b5;margin:0 0 18px">Open EdgeSlide, go to the <b>Pro</b> tab, paste the key and press Activate.</p>
<p style="font:600 15px/1.5 ui-monospace,Menlo,monospace;word-break:break-all;background:#16131f;border:1px solid #2a2638;border-radius:12px;padding:14px">${escHtml(key)}</p>
<p style="color:#a7a2b5;font-size:14px">It is yours for good and works on up to 3 of your Macs. No subscription.</p></div>`;
  return { subject, text, html };
}

/** One key per payment. A retried webhook gets the same answer. */
async function whopWebhook(env, request) {
  if (!env.WHOP_WEBHOOK_SECRET) throw new HTTPError(503, 'Whop is not set up.');
  if (!env.SIGNING_KEY) throw new HTTPError(503, 'No signing key.');
  if (Number(request.headers.get('content-length') || 0) > 262144) throw new HTTPError(413, 'Too large');
  const raw = await readBounded(request, 262144);
  if (!(await whopVerify(env.WHOP_WEBHOOK_SECRET, request.headers, raw))) throw new HTTPError(401, 'Bad signature');
  let ev; try { ev = JSON.parse(raw); } catch { throw new HTTPError(400, 'Bad JSON'); }
  const d = ev && ev.data ? ev.data : {};
  const payId = String(pick(d, 'id', 'payment_id', 'payment.id') || '');
  if (!/^[A-Za-z0-9_-]{4,80}$/.test(payId)) return json({ ok: true, ignored: 'no payment id' });

  if (ev.type === 'refund.created') {
    // A refunded payment turns its key off. The key stays on record so it can be turned back on by hand.
    const pid = String(pick(d, 'payment_id', 'payment.id') || '');
    const order = pid && await getJSON(env, `order:${await env.KV.get(`tx:whop:${pid}`)}`);
    if (order) await putJSON(env, `order:${order.id}`, { ...order, refunded: true, refundedAt: Date.now() });
    return json({ ok: true, refunded: !!order });
  }
  if (ev.type !== 'payment.succeeded') return json({ ok: true, ignored: ev.type || 'unknown' });

  const status = pick(d, 'status', 'substatus');
  if (status && !['paid', 'succeeded', 'completed'].includes(String(status).toLowerCase())) return json({ ok: true, ignored: `status ${status}` });
  const planId = String(pick(d, 'variant_id', 'plan_id', 'plan.id', 'line_items.0.variant_id') || '');
  if (!env.WHOP_PLAN_PRO || planId !== env.WHOP_PLAN_PRO) return json({ ok: true, ignored: 'not an EdgeSlide plan' });   // another product on the same Whop account

  const email = String(pick(d, 'customer_email', 'user.email', 'user_email', 'member.user.email', 'email', 'billing_address.email') || '').trim();
  if (!validEmail(email)) {
    // Paid but nowhere to send it: keep the payment so the owner can send a key by hand.
    await putJSON(env, `whop:nomail:${payId}`, { at: Date.now(), amount: pick(d, 'usd_total', 'total', 'subtotal') }, 90 * 86400);
    return json({ ok: true, stored: 'no email' });
  }
  if (await env.KV.get(`tx:whop:${payId}`)) return json({ ok: true, again: true });

  const { key, keyId } = await mintKey(env.SIGNING_KEY, 'pro');
  const id = crypto.randomUUID().replace(/-/g, '');
  const hash = await emailHash(env, email);
  await putJSON(env, `order:${id}`, { id, payId, keyId, key, at: Date.now(), refunded: false });
  await env.KV.put(`tx:whop:${payId}`, id);
  await env.KV.put(`key:${keyId}`, id);
  const list = (await getJSON(env, `email:${hash}`)) || [];
  list.push(id);
  await putJSON(env, `email:${hash}`, list);

  const m = keyMail(env, key, false);
  const emailed = await sendMail(env, email, m.subject, m.text, m.html);
  // The key exists either way: the buyer can use "Lost my key?" once mail works.
  return json({ ok: true, key: emailed ? 'sent' : 'stored, email not sent' });
}

/** The answer is always the same, whether or not the address bought anything, so it cannot be used to find out who is a customer. */
async function recover(env, request) {
  const raw = await readBounded(request, 4096);
  let body; try { body = JSON.parse(raw); } catch { throw new HTTPError(400, 'Bad JSON'); }
  const email = String(body && body.email || '').trim();
  if (!validEmail(email)) throw new HTTPError(400, 'That does not look like an email address.');
  const ip = request.headers.get('cf-connecting-ip') || 'unknown';
  const rateKey = `rate:recover:${await sha256(ip)}`;
  const tries = Number(await env.KV.get(rateKey) || 0);
  if (tries >= 5) throw new HTTPError(429, 'Too many tries. Please wait an hour.');
  await env.KV.put(rateKey, String(tries + 1), { expirationTtl: 3600 });

  const hash = await emailHash(env, email);
  const ids = (await getJSON(env, `email:${hash}`)) || [];
  for (const id of ids) {
    const order = await getJSON(env, `order:${id}`);
    if (!order || order.refunded) continue;
    const m = keyMail(env, order.key, true);
    await sendMail(env, email, m.subject, m.text, m.html);
  }
  return json({ ok: true, message: 'If that address bought EdgeSlide Pro, the key is on its way. Check spam too.' });
}

/** The app asks once a day: is this key still good, and is it on more than DEVICE_LIMIT Macs? Keys the worker never sold
    (owner keys, keys sent by hand) are always fine. Only the key id and a random per-Mac id are sent. */
async function check(env, request) {
  const raw = await readBounded(request, 2048);
  let body; try { body = JSON.parse(raw); } catch { throw new HTTPError(400, 'Bad JSON'); }
  const keyId = String(body && body.keyId || ''), device = String(body && body.device || '');
  if (!/^[0-9a-f]{16}$/.test(keyId) || !/^[0-9A-Fa-f-]{16,64}$/.test(device)) throw new HTTPError(400, 'Bad request');
  const orderId = await env.KV.get(`key:${keyId}`);
  const order = orderId && await getJSON(env, `order:${orderId}`);
  if (!order) return json({ ok: true, known: false });
  if (order.refunded) return json({ ok: false, reason: 'refunded' });
  const limit = Number(env.DEVICE_LIMIT || 3);
  const devices = Array.isArray(order.devices) ? order.devices : [];
  if (!devices.includes(device)) {
    if (devices.length >= limit) return json({ ok: false, reason: 'devices' });
    devices.push(device);
    await putJSON(env, `order:${order.id}`, { ...order, devices });
  }
  return json({ ok: true, devices: devices.length });
}

/** No email needed: the buyer gives the payment id from their Whop receipt and gets the key back on the page.
    Rate limited, and a refunded payment gets nothing. */
async function claim(env, request) {
  const raw = await readBounded(request, 2048);
  let body; try { body = JSON.parse(raw); } catch { throw new HTTPError(400, 'Bad JSON'); }
  const payId = String(body && body.payId || '').trim();
  if (!/^[A-Za-z0-9_-]{4,80}$/.test(payId)) throw new HTTPError(400, 'That does not look like a payment ID.');
  const ip = request.headers.get('cf-connecting-ip') || 'unknown';
  const rateKey = `rate:claim:${await sha256(ip)}`;
  const tries = Number(await env.KV.get(rateKey) || 0);
  if (tries >= 10) throw new HTTPError(429, 'Too many tries. Please wait an hour.');
  await env.KV.put(rateKey, String(tries + 1), { expirationTtl: 3600 });
  const orderId = await env.KV.get(`tx:whop:${payId}`);
  const order = orderId && await getJSON(env, `order:${orderId}`);
  if (!order || order.refunded) return json({ ok: false, error: 'No key yet for that payment. If you just paid, wait a minute and try again.' }, 404);
  return json({ ok: true, key: order.key });
}

function cors(env, request) {
  const origin = request.headers.get('origin');
  const allowed = env.ALLOWED_ORIGIN || 'https://adityajaindxb.github.io';
  return origin === allowed
    ? { 'access-control-allow-origin': origin, 'access-control-allow-methods': 'POST, OPTIONS', 'access-control-allow-headers': 'content-type', vary: 'origin' }
    : {};
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const headers = cors(env, request);
    try {
      if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers });
      if (url.pathname === '/health') return json({ ok: true }, 200, headers);
      if (request.method === 'POST' && url.pathname === '/whop-webhook') return await whopWebhook(env, request);
      if (request.method === 'POST' && url.pathname === '/claim') {
        const res = await claim(env, request);
        for (const [k, v] of Object.entries(headers)) res.headers.set(k, v);
        return res;
      }
      if (request.method === 'POST' && url.pathname === '/check') return await check(env, request);
      if (request.method === 'POST' && url.pathname === '/recover') {
        const res = await recover(env, request);
        for (const [k, v] of Object.entries(headers)) res.headers.set(k, v);
        return res;
      }
      return json({ error: 'Not found' }, 404, headers);
    } catch (e) {
      if (e instanceof HTTPError) return json({ error: e.message }, e.status, headers);
      console.error(e);
      return json({ error: 'Something went wrong.' }, 500, headers);
    }
  },
};
