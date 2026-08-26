#!/usr/bin/env bash
set -Eeuo pipefail

readonly ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly TEST_TEMP="$(mktemp -d "${TMPDIR:-/tmp}/sam-workshop-tests.XXXXXX")"
trap 'rm -rf "${TEST_TEMP:?}"' EXIT

export WORKSHOP_ROOT="$ROOT"
export SAM_WORKSHOP_STATE_DIR="$TEST_TEMP/state"
export NO_COLOR=1

# shellcheck source=../scripts/lib.sh
source "$ROOT/scripts/lib.sh"

passed=0
failed=0

pass() {
  printf '✓ %s\n' "$1"
  passed=$((passed + 1))
}

fail_test() {
  printf '✗ %s\n' "$1" >&2
  failed=$((failed + 1))
}

assert_equal() {
  local name="$1" expected="$2" actual="$3"
  if [[ "$actual" == "$expected" ]]; then
    pass "$name"
  else
    fail_test "$name (expected '$expected', got '$actual')"
  fi
}

assert_contains() {
  local name="$1" haystack="$2" needle="$3"
  if [[ "$haystack" == *"$needle"* ]]; then
    pass "$name"
  else
    fail_test "$name (missing '$needle')"
  fi
}

test_help() {
  local output
  output="$($ROOT/workshop help)"
  assert_contains "help exposes live demo" "$output" "demo live"
  assert_contains "help exposes offline demo" "$output" "demo offline"
}

test_unknown_command() {
  local status=0
  "$ROOT/workshop" definitely-not-a-command >/dev/null 2>&1 || status=$?
  assert_equal "unknown command uses EX_USAGE" "64" "$status"
}

test_offline_demo() {
  local output
  output="$($ROOT/workshop demo offline)"
  assert_contains "offline mode is labeled" "$output" "simulated"
  assert_contains "offline mode proves expected sum" "$output" "42.7"
  assert_contains "offline mode teaches authorization" "$output" "connectivity did not imply authorization"
}

test_peer_extraction() {
  local input actual
  input='{"srv_name":"everything","type":"mcp","peer_id":"12D3KooWTestPeer"}'
  actual="$(printf '%s\n' "$input" | extract_peer_id_for_service everything)"
  assert_equal "peer parser tolerates field order" "12D3KooWTestPeer" "$actual"

  input=$'{"peer_id":"wrong","srv_name":"other"}\n{"peer_id":"right","srv_name":"everything"}'
  actual="$(printf '%s\n' "$input" | extract_peer_id_for_service everything)"
  assert_equal "peer parser selects service" "right" "$actual"
}

test_redaction() {
  local actual
  actual="$(redact_peer_id '12D3KooWabcdefghijklmnopqrstuvwxyz')"
  assert_equal "peer IDs are compact in narration" "12D3KooWab…uvwxyz" "$actual"
}

test_release_asset_parsing_contract() {
  local json urls archive checksum
  # GitHub formats one asset per line. Keep this fixture formatted the same way.
  json=$'{"browser_download_url":"https://example.test/sam_Darwin_arm64.tar.gz"}\n{"browser_download_url":"https://example.test/sam_0.1.0_checksums.txt"}'
  urls="$(printf '%s\n' "$json" | sed -nE 's/.*"browser_download_url":[[:space:]]*"([^"]+)".*/\1/p')"
  archive="$(printf '%s\n' "$urls" | awk -v suffix='/sam_Darwin_arm64.tar.gz' 'index($0, suffix) == length($0) - length(suffix) + 1 { print; exit }')"
  checksum="$(printf '%s\n' "$urls" | awk 'tolower($0) ~ /checksums?[^\/]*\.txt$/ { print; exit }')"
  assert_equal "release parser selects macOS archive" "https://example.test/sam_Darwin_arm64.tar.gz" "$archive"
  assert_equal "release parser discovers versioned checksum" "https://example.test/sam_0.1.0_checksums.txt" "$checksum"
}

test_token_permissions() {
  local token_file mode
  ensure_private_token
  token_file="$(api_token_file)"
  [[ -s "$token_file" ]] || {
    fail_test "token is generated"
    return
  }
  mode="$(stat -f '%Lp' "$token_file" 2>/dev/null || stat -c '%a' "$token_file")"
  assert_equal "token file uses mode 600" "600" "$mode"
  assert_equal "token is 256-bit hex" "64" "$(wc -c < "$token_file" | tr -d ' ' | awk '{print $1 - 1}')"
}

test_symlink_token_rejected() {
  local state target status=0
  state="$(state_dir)"
  mkdir -p "$state"
  target="$TEST_TEMP/not-a-token"
  printf 'do-not-overwrite\n' > "$target"
  rm -f "$(api_token_file)"
  ln -s "$target" "$(api_token_file)"
  (ensure_private_token) >/dev/null 2>&1 || status=$?
  if [[ "$status" -ne 0 && "$(< "$target")" == "do-not-overwrite" ]]; then
    pass "symlinked token file is rejected"
  else
    fail_test "symlinked token file is rejected"
  fi
  rm -f "$(api_token_file)"
}

test_help
test_unknown_command
test_offline_demo
test_peer_extraction
test_redaction
test_release_asset_parsing_contract
test_token_permissions
test_symlink_token_rejected

printf '\n%d passed, %d failed\n' "$passed" "$failed"
[[ "$failed" -eq 0 ]]
