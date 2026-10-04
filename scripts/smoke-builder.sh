#!/usr/bin/env bash
# Checks a builder image the way `larakube new` uses it: the tools are there, and a real Laravel
# app can be scaffolded with them.
#   scripts/smoke-builder.sh <image>
set -euo pipefail

image="${1:?image}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

docker run --rm "$image" sh -c 'php -v | head -n1 && composer --version && node -v && npm -v && laravel --version'

docker run --rm -v "$work:/var/www/html" -e COMPOSER_CACHE_DIR=/dev/null -e COMPOSER_ALLOW_SUPERUSER=1 \
  -e SHOW_WELCOME_MESSAGE=false --user root "$image" \
  sh -c 'laravel new smoke-app --no-interaction --database=sqlite --no-boost >/dev/null'

test -f "$work/smoke-app/artisan" || { echo "laravel new did not create an app" >&2; exit 1; }

echo "ok: $image"
