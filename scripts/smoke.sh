#!/usr/bin/env bash
# Starts a workspace image the way LaraKube CLI runs it and checks that the editor, its
# language server and the runtime's toolchain are there.
#   scripts/smoke.sh <image> <runtime>
set -euo pipefail

image="${1:?image}"
runtime="${2:?runtime}"
name="ws-smoke-$$"
key_dir="$(mktemp -d)"
trap 'docker rm -f "$name" >/dev/null 2>&1 || true; rm -rf "$key_dir"' EXIT

echo fake > "$key_dir/deploy-key"
chmod 644 "$key_dir/deploy-key"

docker run -d --name "$name" -v "$key_dir:/etc/workspace:ro" \
  -e HOME=/home/coder -e WORKSPACE_REPO= -e WORKSPACE_BRANCH=main \
  -e GIT_AUTHOR_NAME=Smoke -e GIT_AUTHOR_EMAIL=smoke@example.com \
  "$image" >/dev/null

for _ in $(seq 1 30); do
  if docker exec "$name" test -f /home/coder/.config/fresh/config.json 2>/dev/null; then
    ready=1
    break
  fi
  sleep 1
done

if [ "${ready:-0}" != "1" ]; then
  echo "the workspace did not start" >&2
  docker logs "$name" >&2
  exit 1
fi

check() {
  docker exec "$name" bash -lc "$1" >/dev/null || { echo "missing: $1" >&2; exit 1; }
}

check 'test "$(id -u)" = 1000'
check 'git --version'
check 'fresh --version'
check 'grep -q "\"check_for_updates\": false" ~/.config/fresh/config.json'
check 'typescript-language-server --version'

case "$runtime" in
  php) check 'php -v && composer --version && node -v && php -m | grep -q pdo_pgsql && php -m | grep -qx gd && php -m | grep -qx exif && php -m | grep -qx mongodb && php -m | grep -qx intl && phpactor --version' ;;
  node) check 'node -v && npm -v' ;;
  python) check 'python3 --version && pip --version' ;;
  java) check 'java -version' ;;
  dotnet) check 'dotnet --version' ;;
  go) check 'go version' ;;
  rust) check 'cargo --version' ;;
  *) echo "unknown runtime $runtime" >&2; exit 1 ;;
esac

echo "ok: $image"
