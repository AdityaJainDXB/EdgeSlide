# How the Pro key works

## The key

`EDGE-PRO-XXXXXX-XXXXXX-...` is a 12-byte payload followed by its 64-byte **Ed25519 signature**, written in Crockford base32.

| Byte | Meaning |
| --- | --- |
| 0 | format version (1) |
| 1 | tier: 1 = Pro, 3 = owner (never sold) |
| 2 to 9 | key id (random) |
| 10 to 11 | day the key was made, counted from 1 January 2026 |

The app holds only the **public** key (`LicenseKey.publicKeyHex` in `License.swift`) and checks the signature on your Mac. It never contacts a server to do so. A key can't be made without the **private** key, which lives only on the licence worker (as a secret) and with the owner. It is never in this repository.

## Where the key comes from

1. A buyer pays on Whop.
2. Whop calls `POST /whop-webhook` on the licence worker ([server/license-worker](../server/license-worker)). The call is signed; the worker checks the signature and that the plan is the EdgeSlide Pro plan.
3. The worker mints a key, stores it against a salted hash of the buyer's email, and emails the key to them. One key per payment, even if Whop retries.
4. "Lost my key?" on the website sends the key again, only to the same address.
5. A refund marks the order refunded in the worker so the key isn't re-sent.

## What this does and doesn't stop

- It stops casual sharing of the feature switch: the free build and the paid build are the same binary, and Pro features simply don't run without a valid key.
- It does not stop someone who edits the source and removes the check. The licence forbids that, but no offline scheme can prevent it. The price is low on purpose, so paying is easier than cracking.
- Once a day the app sends the key id and a random per-Mac id to `POST /check`. The worker answers if the key was refunded or is on more than 3 Macs, and the app then switches Pro off. If the server can't be reached, nothing changes, so Pro keeps working offline. Keys the worker never sold (owner keys, keys sent by hand) are always accepted.

## Rotating the signing key

Generate a new pair, put the new public key in `License.swift`, put the new private key in the worker's `SIGNING_KEY` secret, and ship an update. Old keys stop working, so only do this if the private key leaks, and re-issue keys to buyers if you do.
