#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SERVER_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ROOT_DIR="$(cd "$SERVER_DIR/.." && pwd)"

DEVICE_ID="${1:-${DEVICE_ID:-emulator-5554}}"
WORKER_PORT="${WORKER_PORT:-8787}"
HARNESS_PORT="${HARNESS_PORT:-8799}"
GOOGLE_CLIENT_ID="${GOOGLE_CLIENT_ID:-local-test-client-id}"
JWT_SECRET="${JWT_SECRET:-local-dev-jwt-secret-at-least-32-bytes-long}"

TMP_BASE="${TMPDIR:-/tmp}"
STATE_DIR="$(mktemp -d "${TMP_BASE%/}/heartry_d1_state.XXXXXX")"
HARNESS_LOG="$(mktemp "${TMP_BASE%/}/heartry_harness.XXXXXX")"
WORKER_LOG="$(mktemp "${TMP_BASE%/}/heartry_worker.XXXXXX")"
HARNESS_PID=""
WORKER_PID=""

cleanup() {
  local exit_code=$?
  if [[ -n "$WORKER_PID" ]] && kill -0 "$WORKER_PID" 2>/dev/null; then
    kill "$WORKER_PID" 2>/dev/null || true
    wait "$WORKER_PID" 2>/dev/null || true
  fi
  if [[ -n "$HARNESS_PID" ]] && kill -0 "$HARNESS_PID" 2>/dev/null; then
    kill "$HARNESS_PID" 2>/dev/null || true
    wait "$HARNESS_PID" 2>/dev/null || true
  fi
  rm -rf "$STATE_DIR"
  if [[ $exit_code -ne 0 ]]; then
    echo ""
    echo "--- Harness log ($HARNESS_LOG) ---"
    cat "$HARNESS_LOG" 2>/dev/null || true
    echo "--- Worker log ($WORKER_LOG) ---"
    cat "$WORKER_LOG" 2>/dev/null || true
  else
    rm -f "$HARNESS_LOG" "$WORKER_LOG"
  fi
  exit "$exit_code"
}
trap cleanup EXIT INT TERM

wait_for_url() {
  local url="$1"
  local label="$2"
  local attempts=40
  for ((i = 1; i <= attempts; i++)); do
    if curl -sf --max-time 2 "$url" >/dev/null 2>&1; then
      return 0
    fi
    sleep 0.5
  done
  echo "Timed out waiting for $label at $url" >&2
  return 1
}

echo "==> Checking prerequisites..."
for cmd in node pnpm flutter curl; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Missing required command: $cmd" >&2
    exit 1
  fi
done

echo "==> Applying D1 migrations to isolated state dir ($STATE_DIR)..."
cd "$SERVER_DIR"
printf 'y\n' | pnpm exec wrangler d1 migrations apply heartry-sync-db --local --persist-to "$STATE_DIR" >/dev/null

echo "==> Starting RS256 JWKS & Device B harness on port $HARNESS_PORT..."
HARNESS_PORT="$HARNESS_PORT" \
WORKER_URL="http://127.0.0.1:$WORKER_PORT" \
GOOGLE_CLIENT_ID="$GOOGLE_CLIENT_ID" \
STATE_DIR="$STATE_DIR" \
SERVER_DIR="$SERVER_DIR" \
node "$SCRIPT_DIR/device_b_sync_harness.mjs" >"$HARNESS_LOG" 2>&1 &
HARNESS_PID=$!
wait_for_url "http://127.0.0.1:$HARNESS_PORT/jwks.json" "Device B harness"

echo "==> Starting local Wrangler Worker on port $WORKER_PORT..."
pnpm exec wrangler dev --local --persist-to "$STATE_DIR" --ip 0.0.0.0 --port "$WORKER_PORT" \
  --var "GOOGLE_CLIENT_ID:$GOOGLE_CLIENT_ID" \
  --var "GOOGLE_JWKS_URL:http://127.0.0.1:$HARNESS_PORT/jwks.json" \
  --var "JWT_SECRET:$JWT_SECRET" >"$WORKER_LOG" 2>&1 &
WORKER_PID=$!
wait_for_url "http://127.0.0.1:$WORKER_PORT/" "Wrangler dev Worker"

echo "==> Running Flutter 2-device sync integration test on '$DEVICE_ID'..."
cd "$ROOT_DIR"
flutter test integration_test/sync_test.dart -d "$DEVICE_ID" \
  --dart-define="SYNC_BASE_URL=http://10.0.2.2:$WORKER_PORT" \
  --dart-define="HARNESS_URL=http://10.0.2.2:$HARNESS_PORT"

echo "==> Verifying isolated local D1 state..."
cd "$SERVER_DIR"
pnpm exec wrangler d1 execute heartry-sync-db --local --persist-to "$STATE_DIR" --command \
  "SELECT title, version, sync_seq, is_hard_deleted FROM poems ORDER BY sync_seq; SELECT name, version, sync_seq, deleted_at FROM templates ORDER BY sync_seq; SELECT name, theme, accent_color, version, sync_seq FROM user_prefs; SELECT id, name, revoked_at FROM devices; SELECT provider, email FROM auth_accounts; SELECT primary_email, backup_device_id, sync_seq, tombstones_purged_before_seq FROM users;"

echo "==> 2-device sync integration test PASSED!"
