// Mint a licence key by hand (for example to send one to someone whose email never arrived).
//   node scripts/mint-key.mjs pro      a Pro key
//   node scripts/mint-key.mjs admin    an owner key, never sold
// The private signing key comes from $EDGESLIDE_SIGNING_KEY (64 hex characters) or the file named in
// $EDGESLIDE_SIGNING_KEY_FILE. It is never stored in this repository.
import { readFileSync } from 'node:fs';
import { mintKey } from '../server/license-worker/src/key.js';

const hex = process.env.EDGESLIDE_SIGNING_KEY
  ?? (process.env.EDGESLIDE_SIGNING_KEY_FILE && readFileSync(process.env.EDGESLIDE_SIGNING_KEY_FILE, 'utf8').trim());
if (!hex) { console.error('Set EDGESLIDE_SIGNING_KEY or EDGESLIDE_SIGNING_KEY_FILE.'); process.exit(1); }
console.log((await mintKey(hex, process.argv[2] === 'admin' ? 'admin' : 'pro')).key);
