// EdgeSlide licence keys. The same format the app checks offline (Sources/EdgeSlide/License.swift):
//   EDGE-PRO-XXXXXX-XXXXXX-...   a 12-byte payload followed by its 64-byte Ed25519 signature, Crockford base32.
//   payload: [0] format version (1)  [1] tier (1 = Pro, 3 = Owner)  [2..9] key id  [10..11] issue day since 1 Jan 2026
// The private key only ever lives on the worker (a secret) and in the owner's own safe place.

const ALPHABET = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
const PKCS8_ED25519_PREFIX = '302e020100300506032b657004220420';   // wraps a raw 32-byte Ed25519 seed

export const TIER = { pro: 1, admin: 3 };

export function base32(bytes) {
  let bits = 0, value = 0, out = '';
  for (const b of bytes) {
    value = (value << 8) | b; bits += 8;
    while (bits >= 5) { out += ALPHABET[(value >>> (bits - 5)) & 31]; bits -= 5; }
  }
  if (bits > 0) out += ALPHABET[(value << (5 - bits)) & 31];
  return out;
}

const fromHex = (hex) => Uint8Array.from(hex.match(/../g).map((h) => parseInt(h, 16)));
const toHex = (bytes) => [...bytes].map((b) => b.toString(16).padStart(2, '0')).join('');

/** Mint a signed key. `privateHex` is the 32-byte seed in hex. Returns { key, keyId }. */
export async function mintKey(privateHex, tier = 'pro', now = Date.now()) {
  if (!/^[0-9a-f]{64}$/i.test(privateHex || '')) throw new Error('The signing key must be 64 hex characters.');
  const payload = new Uint8Array(12);
  payload[0] = 1;
  payload[1] = tier === 'admin' ? TIER.admin : TIER.pro;
  crypto.getRandomValues(payload.subarray(2, 10));
  const day = Math.max(0, Math.floor((now - Date.UTC(2026, 0, 1)) / 86400000));
  payload[10] = (day >> 8) & 255; payload[11] = day & 255;
  const pkcs8 = fromHex(PKCS8_ED25519_PREFIX + privateHex);
  const key = await crypto.subtle.importKey('pkcs8', pkcs8, { name: 'Ed25519' }, false, ['sign']);
  const signature = new Uint8Array(await crypto.subtle.sign({ name: 'Ed25519' }, key, payload));
  const all = new Uint8Array(76); all.set(payload); all.set(signature, 12);
  const body = base32(all).match(/.{1,6}/g).join('-');
  return { key: `EDGE-${tier === 'admin' ? 'ADM' : 'PRO'}-${body}`, keyId: toHex(payload.subarray(2, 10)) };
}
