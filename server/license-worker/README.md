# EdgeSlide licence worker

A small Cloudflare Worker that turns a Whop payment into a signed licence key and emails it.

| Route | What |
| --- | --- |
| `POST /whop-webhook` | Whop says a payment succeeded (or was refunded). One payment makes one key, emailed to the buyer. |
| `POST /recover` | "Lost my key?" Sends the key for that email back to that email. Same answer whether or not the address bought anything. Five tries an hour per address. |
| `POST /check` | The app's daily check: refunded? on more than 3 Macs? Takes a key id and a random Mac id. |
| `GET /health` | `{ "ok": true }` |

The key format is in [`src/key.js`](src/key.js) and [`docs/PROTECTING_PAID_FEATURES.md`](../../docs/PROTECTING_PAID_FEATURES.md). It is the same format the app checks offline, and the tests cross-check the shape.

## Test

```bash
npm test
```

## Set up (once)

You need a Cloudflare account, a Whop business with the EdgeSlide Pro plan, and a mail service (Brevo or Resend) with a verified sender.

1. `npm install`
2. `scripts/setup.sh` creates the KV namespace, asks for each secret and deploys. Put the namespace id in `wrangler.toml` and set `MAIL_FROM` first.
3. In Whop, **Developer → Webhooks**: add a webhook to `https://<your-worker>.workers.dev/whop-webhook` for `payment.succeeded` and `refund.created`. Whop shows you its signing secret; that is `WHOP_WEBHOOK_SECRET`.
4. Put the worker's address into `web/pro.html` (`const WORKER = ...`).
5. Make the Whop plan visible.

### Secrets

Never put these in a file in the repository. Set each with `npx wrangler secret put NAME`.

| Name | What |
| --- | --- |
| `SIGNING_KEY` | Ed25519 private key, 64 hex characters. Its public half is in `Sources/EdgeSlide/License.swift`. |
| `WHOP_WEBHOOK_SECRET` | Whop's signing secret for the webhook |
| `EMAIL_PEPPER` | A long random string. Emails are stored only as a salted hash. |
| `MAIL_API_KEY` | Key for Brevo or Resend |

For local work put them in `.dev.vars` (git-ignored) and run `npx wrangler dev`.

## Sending a key by hand

```bash
EDGESLIDE_SIGNING_KEY_FILE=/path/to/signing-private.hex node ../../scripts/mint-key.mjs pro
```
