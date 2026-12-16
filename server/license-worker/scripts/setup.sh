#!/usr/bin/env bash
# One-time setup for the licence worker. Run it from server/license-worker after `npm install`.
# It does NOT contain or print any secret: every secret is typed in (or piped) at the prompt.
set -euo pipefail
cd "$(dirname "$0")/.."

echo "1/3  Creating the KV namespace..."
npx wrangler kv namespace create EDGESLIDE_LICENSES
echo "     Copy the id it printed into wrangler.toml (kv_namespaces.id), and set MAIL_FROM."
read -r -p "     Press Enter once wrangler.toml is updated... " _

echo "2/3  Setting secrets (each one is asked for; nothing is stored in a file)."
for name in SIGNING_KEY WHOP_WEBHOOK_SECRET EMAIL_PEPPER MAIL_API_KEY; do
  echo "     $name:"
  npx wrangler secret put "$name"
done

echo "3/3  Deploying..."
npx wrangler deploy
echo "Done. In Whop (Developer > Webhooks) point a webhook at <your worker url>/whop-webhook for payment.succeeded and refund.created."
