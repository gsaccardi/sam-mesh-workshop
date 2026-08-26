#!/usr/bin/env bash
set -Eeuo pipefail

readonly ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly SOURCE="$ROOT/scripts/render-preview.swift"
readonly OUTPUT="${1:-$ROOT/assets/workshop-preview.gif}"
readonly CACHE="$ROOT/.workshop/swift-module-cache"
readonly LOG="$ROOT/.workshop/render-preview.log"

command -v swift >/dev/null 2>&1 || {
  printf 'Swift is required. Install the macOS Command Line Tools with xcode-select --install.\n' >&2
  exit 1
}

mkdir -p "$CACHE" "$(dirname "$OUTPUT")"

render() {
  local sdk="${1:-}"
  if [[ -n "$sdk" ]]; then
    swift -sdk "$sdk" -module-cache-path "$CACHE" "$SOURCE" "$OUTPUT" >"$LOG" 2>&1
  else
    swift -module-cache-path "$CACHE" "$SOURCE" "$OUTPUT" >"$LOG" 2>&1
  fi
}

# The active Command Line Tools normally provide a matching SDK. Some upgraded
# Macs retain older compatible SDKs while the active SDK briefly leads the
# compiler by a patch version, so fall back through those local SDKs.
if render; then
  cat "$LOG"
  exit 0
fi

for sdk in /Library/Developer/CommandLineTools/SDKs/MacOSX*.sdk; do
  [[ -d "$sdk" ]] || continue
  if render "$sdk"; then
    printf 'Rendered with compatible SDK: %s\n' "$sdk"
    cat "$LOG"
    exit 0
  fi
done

cat "$LOG" >&2
printf 'Unable to render the preview with any installed macOS SDK.\n' >&2
exit 1
