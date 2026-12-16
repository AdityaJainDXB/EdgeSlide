#!/usr/bin/env bash
# The check that runs before the website is published. It stops a broken page going live:
#   1. every local link and asset a page points to exists
#   2. nothing that looks like a secret or a private key is in web/
#   3. no unfinished placeholder (REPLACE_ ...) is left in web/
#   4. pro.html still has its WORKER and CHECKOUT settings (empty means not on sale yet)
set -euo pipefail
cd "$(dirname "$0")/../web"
fail=0

echo "Checking local links..."
while IFS= read -r page; do
  grep -oE '(href|src)="[^"#?:]+(#[^"]*)?"' "$page" | sed -E 's/^(href|src)="//; s/"$//; s/#.*$//' | sort -u | while read -r ref; do
    [ -z "$ref" ] && continue
    case "$ref" in /*|http*|mailto:*) continue;; esac
    dir=$(dirname "$page")
    if [ ! -e "$dir/$ref" ]; then echo "  missing: $page -> $ref"; echo x >> /tmp/gate-fail.$$; fi
  done
done < <(find . -name '*.html')
[ -f /tmp/gate-fail.$$ ] && { rm -f /tmp/gate-fail.$$; fail=1; }

echo "Checking for secrets..."
if grep -rnE "BEGIN ((RSA|EC|OPENSSH) )?PRIVATE KEY|EDGE-ADM-|signing-private|MAIL_API_KEY\s*=|api-key['\"]?\s*[:=]\s*['\"][A-Za-z0-9]{20,}" . ; then
  echo "  a secret-looking string is in web/"; fail=1
fi

echo "Checking for placeholders..."
if grep -rn "REPLACE_" . ; then echo "  an unfinished placeholder is in web/"; fail=1; fi

echo "Checking the worker address..."
if ! grep -q "^const WORKER = " pro.html || ! grep -q "^const CHECKOUT = " pro.html; then echo "  pro.html is missing the WORKER or CHECKOUT setting"; fail=1; fi

[ "$fail" = 0 ] && echo "Site gate passed." || { echo "Site gate FAILED."; exit 1; }
