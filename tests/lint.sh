#!/usr/bin/env bash
set -Eeuo pipefail

readonly ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"

failures=0

check() {
  local label="$1"
  shift
  if "$@"; then
    printf '✓ %s\n' "$label"
  else
    printf '✗ %s\n' "$label" >&2
    failures=$((failures + 1))
  fi
}

check_bash_syntax() {
  local file
  while IFS= read -r file; do
    bash -n "$file" || return 1
  done < <(find "$ROOT" -type f \( -name '*.sh' -o -name 'workshop' \) -not -path '*/.workshop/*' | sort)
}

check_executable_bits() {
  local file
  for file in \
    "$ROOT/workshop" \
    "$ROOT/scripts/render-preview.sh" \
    "$ROOT/tests/lint.sh" \
    "$ROOT/tests/test.sh"; do
    [[ -x "$file" ]] || {
      printf '%s is not executable\n' "$file" >&2
      return 1
    }
  done
}

check_conflict_markers() {
  local file
  while IFS= read -r file; do
    [[ "$file" == "$ROOT/tests/lint.sh" ]] && continue
    if grep -Iq . "$file" && grep -nE '^(<<<<<<<|=======|>>>>>>>)' "$file" >/dev/null; then
      printf 'Conflict marker in %s\n' "$file" >&2
      return 1
    fi
  done < <(find "$ROOT" -type f -not -path '*/.git/*' -not -path '*/.workshop/*' | sort)
}

check_local_markdown_links() {
  local source source_dir link target
  while IFS= read -r source; do
    source_dir="$(dirname "$source")"
    while IFS= read -r link; do
      target="${link#*(}"
      target="${target%)}"
      target="${target%%#*}"
      case "$target" in
        ''|http://*|https://*|mailto:*|'#'*) continue ;;
      esac
      if [[ ! -e "$source_dir/$target" ]]; then
        printf 'Broken local link in %s: %s\n' "${source#$ROOT/}" "$target" >&2
        return 1
      fi
    done < <(grep -Eo '\[[^][]+\]\([^()]+\)' "$source" || true)
  done < <(find "$ROOT" -type f -name '*.md' -not -path '*/.git/*' -not -path '*/.workshop/*' | sort)
}

check_runtime_ignored() {
  git -C "$ROOT" check-ignore -q .workshop/example-secret
}

check_required_files() {
  local file
  for file in \
    README.md WORKSHOP.md FACILITATOR_GUIDE.md SECURITY.md CONTRIBUTING.md \
    LICENSE Makefile assets/workshop-preview.gif docs/architecture.md \
    docs/troubleshooting.md scripts/render-preview.sh \
    scripts/render-preview.swift; do
    [[ -s "$ROOT/$file" ]] || {
      printf 'Missing or empty required file: %s\n' "$file" >&2
      return 1
    }
  done
}

check "Bash syntax" check_bash_syntax
check "Executable entrypoints" check_executable_bits
check "No merge-conflict markers" check_conflict_markers
check "Local Markdown links" check_local_markdown_links
check "Runtime state is ignored" check_runtime_ignored
check "Required workshop documents" check_required_files

if command -v shellcheck >/dev/null 2>&1; then
  # SC1091: source paths are constructed from the repository root.
  check "ShellCheck" shellcheck -x -e SC1091 \
    "$ROOT/workshop" \
    "$ROOT/scripts/lib.sh" \
    "$ROOT/scripts/commands.sh" \
    "$ROOT/scripts/render-preview.sh" \
    "$ROOT/tests/lint.sh" \
    "$ROOT/tests/test.sh"
else
  printf '! shellcheck not installed; portable syntax checks still ran\n'
fi

if [[ "$failures" -gt 0 ]]; then
  printf '\n%d lint check(s) failed\n' "$failures" >&2
  exit 1
fi

printf '\nAll lint checks passed\n'
