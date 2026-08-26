#!/usr/bin/env bash

command_help() {
  cat <<'HELP'
SAM Mesh Workshop — a safe, repeatable tour of agent-to-agent capabilities

Usage:
  ./workshop <command>

Participant path:
  doctor         Check macOS, tools, ports, and SAM availability
  install        Download verified SAM release binaries into .workshop/bin
  join           Enroll this node with a human-controlled browser login
  up              Start the local, loopback-only SAM sidecar
  demo live       Discover and call a remote MCP tool across the mesh
  down            Gracefully stop this workshop's node

Presenter path:
  demo offline    Run a deterministic rehearsal without SAM or a network
  status          Inspect the process and workshop-local state
  help            Show this help

Configuration:
  SAM_CONTROL_PLANE_URL   Mesh hub (default: https://hub.sam-mesh.dev)
  SAM_REMOTE_PEER_ID      Skip discovery and target this peer directly
  NO_COLOR=1              Disable ANSI color

Read WORKSHOP.md before using a public mesh. Only invoke tools you trust.
HELP
}

command_doctor() {
  local failures=0
  local os_name architecture item path

  heading "Mac readiness check"
  os_name="$(uname -s)"
  architecture="$(uname -m)"

  if [[ "$os_name" == "Darwin" ]]; then
    success "macOS detected ($architecture)"
  elif [[ "${SAM_WORKSHOP_ALLOW_NON_MACOS:-0}" == "1" ]]; then
    warn "Running on $os_name; allowed for CI/testing"
  else
    fail "This participant setup targets macOS; detected $os_name"
    failures=$((failures + 1))
  fi

  case "$architecture" in
    arm64|x86_64) success "Supported CPU architecture: $architecture" ;;
    *)
      fail "Unsupported CPU architecture: $architecture"
      failures=$((failures + 1))
      ;;
  esac

  for item in awk bash curl install openssl sed shasum tar; do
    if path="$(command -v "$item" 2>/dev/null)"; then
      success "$item → $path"
    else
      fail "Missing required command: $item"
      failures=$((failures + 1))
    fi
  done

  if path="$(sam_node_bin 2>/dev/null)"; then
    success "sam-node → $path"
  else
    warn "sam-node is not installed yet; run './workshop install'"
  fi

  if path="$(mcp_client_bin 2>/dev/null)"; then
    success "mcp-client → $path"
  else
    warn "mcp-client is not installed yet; run './workshop install'"
  fi

  if node_is_running; then
    success "Workshop node is already running (PID $(node_pid))"
  elif command -v lsof >/dev/null 2>&1 && lsof -nP -iTCP:8080 -sTCP:LISTEN >/dev/null 2>&1; then
    warn "TCP port 8080 is occupied by another process"
  else
    success "TCP port 8080 is available"
  fi

  heading "Mesh target"
  info "$(control_plane_url)"
  info "Public meshes are shared environments; expose no sensitive tools or data."

  if [[ "$failures" -gt 0 ]]; then
    fail "$failures blocking check(s) failed"
    return 1
  fi
  success "This machine is ready for the workshop"
}

command_install() {
  local os_name architecture release_arch archive_name release_version
  local api_url release_json asset_urls download_url checksum_url destination

  require_command curl
  require_command sed
  require_command shasum
  require_command tar

  os_name="$(uname -s)"
  [[ "$os_name" == "Darwin" ]] || die "The workshop installer supports macOS only."

  architecture="$(uname -m)"
  case "$architecture" in
    arm64) release_arch="arm64" ;;
    x86_64) release_arch="x86_64" ;;
    *) die "No SAM release is available for architecture '$architecture'." ;;
  esac

  if [[ -n "${SAM_VERSION:-}" ]]; then
    api_url="https://api.github.com/repos/google/sam/releases/tags/${SAM_VERSION}"
  else
    api_url="https://api.github.com/repos/google/sam/releases/latest"
  fi

  info "Resolving the google/sam release"
  release_json="$(curl -fsSL --retry 3 "$api_url")"
  release_version="$(printf '%s\n' "$release_json" | sed -nE 's/.*"tag_name":[[:space:]]*"([^"]+)".*/\1/p' | head -n 1)"
  [[ -n "$release_version" ]] || die "Could not resolve the requested SAM release."

  archive_name="sam_Darwin_${release_arch}.tar.gz"
  asset_urls="$(printf '%s\n' "$release_json" | sed -nE 's/.*"browser_download_url":[[:space:]]*"([^"]+)".*/\1/p')"
  download_url="$(printf '%s\n' "$asset_urls" | awk -v suffix="/$archive_name" 'index($0, suffix) == length($0) - length(suffix) + 1 { print; exit }')"
  checksum_url="$(printf '%s\n' "$asset_urls" | awk 'tolower($0) ~ /checksums?[^\/]*\.txt$/ { print; exit }')"
  [[ -n "$download_url" ]] || die "Release $release_version does not contain $archive_name."
  [[ -n "$checksum_url" ]] || die "Release $release_version does not publish a checksum file; refusing an unverified install."
  destination="$(state_dir)/bin"
  mkdir -p "$destination"

  heading "Install SAM $release_version"
  info "Destination: $destination"

  (
    set -Eeuo pipefail
    local temporary_dir expected actual binary members
    temporary_dir="$(mktemp -d "${TMPDIR:-/tmp}/sam-workshop.XXXXXX")"
    trap 'rm -rf "${temporary_dir:?}"' EXIT

    curl -fsSL --retry 3 -o "$temporary_dir/$archive_name" "$download_url"
    curl -fsSL --retry 3 -o "$temporary_dir/checksums.txt" "$checksum_url"

    expected="$(awk -v file="$archive_name" '$2 == file { print $1; exit }' "$temporary_dir/checksums.txt")"
    [[ -n "$expected" ]] || die "Release checksum does not include $archive_name."
    actual="$(shasum -a 256 "$temporary_dir/$archive_name" | awk '{ print $1 }')"
    [[ "$actual" == "$expected" ]] || die "Checksum verification failed; archive was not installed."
    success "SHA-256 checksum verified"

    members="$(tar -tzf "$temporary_dir/$archive_name")"
    for binary in sam-node mcp-client; do
      printf '%s\n' "$members" | grep -Fxq "$binary" || die "Release archive is missing $binary."
    done
    tar -xzf "$temporary_dir/$archive_name" -C "$temporary_dir" sam-node mcp-client
    for binary in sam-node mcp-client; do
      [[ -f "$temporary_dir/$binary" && ! -L "$temporary_dir/$binary" ]] || die "Release member $binary is not a regular file."
      install -m 0755 "$temporary_dir/$binary" "$destination/$binary"
    done
  )

  success "Installed sam-node and mcp-client without sudo"
  info "Next: ./workshop join"
}

command_join() {
  local node_bin data_dir target
  node_bin="$(sam_node_bin 2>/dev/null)" || die "sam-node was not found. Run './workshop install'."
  data_dir="$(node_data_dir)"
  target="$(control_plane_url)"
  mkdir -p "$data_dir"

  heading "Human-controlled enrollment"
  info "Target: $target"
  warn "This is a public community mesh. Use workshop-safe data only."
  info "Your browser will ask you to authenticate; SAM stores identity under:"
  info "$data_dir"
  printf '\n'

  "$node_bin" --data-dir "$data_dir" join "$target"
  success "Node identity enrolled"
  info "Next: ./workshop up"
}

command_up() {
  local node_bin data_dir token_file target
  node_bin="$(sam_node_bin 2>/dev/null)" || die "sam-node was not found. Run './workshop install'."
  data_dir="$(node_data_dir)"
  token_file="$(api_token_file)"
  target="$(control_plane_url)"

  if node_is_running; then
    success "Workshop node is already running (PID $(node_pid))"
    return 0
  fi

  if command -v lsof >/dev/null 2>&1 && lsof -nP -iTCP:8080 -sTCP:LISTEN >/dev/null 2>&1; then
    die "TCP port 8080 is already occupied. Inspect it with 'lsof -nP -iTCP:8080 -sTCP:LISTEN' and stop it only if appropriate."
  fi

  ensure_private_token
  mkdir -p "$data_dir"

  heading "Start the local mesh gateway"
  info "MCP endpoint: $(mcp_url) (loopback only)"
  info "Node state: $data_dir"

  "$node_bin" \
    --data-dir "$data_dir" \
    --control-plane "$target" \
    run \
    --api-token-path "$token_file" \
    --bind-addr "127.0.0.1:8080" \
    --announce-private=false \
    --daemonize

  if node_is_running; then
    success "SAM node is running (PID $(node_pid))"
    info "Next: ./workshop demo live"
  else
    warn "The daemon command returned, but the PID could not be verified."
    info "Inspect: $(node_data_dir)/sam-node.log"
    return 1
  fi
}

command_status() {
  heading "Workshop node status"
  if node_is_running; then
    success "Running (PID $(node_pid))"
  else
    warn "Not running"
  fi

  printf '  %-14s %s\n' "MCP endpoint" "$(mcp_url)"
  printf '  %-14s %s\n' "Mesh" "$(control_plane_url)"
  printf '  %-14s %s\n' "State" "$(node_data_dir)"
  printf '  %-14s %s\n' "Logs" "$(node_data_dir)/sam-node.log"

  if [[ -s "$(api_token_file)" ]]; then
    success "API token exists with mode $(stat -f '%Lp' "$(api_token_file)" 2>/dev/null || stat -c '%a' "$(api_token_file)" 2>/dev/null || printf '?')"
  else
    warn "API token has not been generated"
  fi
}

run_mcp() {
  local client token
  client="$(mcp_client_bin 2>/dev/null)" || die "mcp-client was not found. Run './workshop install'."
  token="$(read_api_token)" || die "API token is missing. Run './workshop up'."
  "$client" -url "$(mcp_url)" -token "$token" "$@"
}

command_demo_live() {
  local client token discovery peer_id peer_display
  local service_name tool_name discovery_timeout

  node_is_running || die "The local node is not running. Run './workshop up'."
  client="$(mcp_client_bin 2>/dev/null)" || die "mcp-client was not found. Run './workshop install'."
  token="$(read_api_token)" || die "API token is missing. Run './workshop up'."
  service_name="${SAM_REMOTE_SERVICE_NAME:-everything}"
  tool_name="${SAM_REMOTE_TOOL_NAME:-everything.get-sum}"
  discovery_timeout="${SAM_DISCOVERY_TIMEOUT:-10}"

  heading "1/4 — The local MCP contract"
  info "An agent talks to one loopback endpoint; SAM handles the mesh."
  run_mcp -list -timeout 10

  heading "2/4 — Mesh visibility"
  info "Ask the node—not the public internet—for its current mesh view."
  run_mcp -tool get_mesh_info -args '{}' -timeout 10

  heading "3/4 — Capability discovery"
  if [[ -n "${SAM_REMOTE_PEER_ID:-}" ]]; then
    peer_id="$SAM_REMOTE_PEER_ID"
    info "Using peer supplied by SAM_REMOTE_PEER_ID."
  else
    info "Looking for an '$service_name' MCP provider for ${discovery_timeout}s…"
    discovery="$($client \
      -url "$(sidecar_url)" \
      -token "$token" \
      -stream \
      -timeout "$discovery_timeout" \
      -args '{"type":"mcp"}')" || {
        fail "Service discovery failed."
        printf '%s\n' "$discovery" >&2
        return 1
      }
    printf '%s\n' "$discovery"
    peer_id="$(printf '%s\n' "$discovery" | extract_peer_id_for_service "$service_name" | head -n 1)"
    [[ -n "$peer_id" ]] || {
      fail "No '$service_name' service appeared during discovery."
      info "Retry, use './workshop demo offline', or set SAM_REMOTE_PEER_ID."
      return 1
    }
  fi
  peer_display="$(redact_peer_id "$peer_id")"
  success "Selected provider $peer_display"

  info "The remote peer advertises tools through the local gateway:"
  run_mcp -tool find_remote_tools -timeout 15 -args "{\"peer_id\":\"$peer_id\"}"

  heading "4/4 — Policy-gated remote execution"
  info "Calling $tool_name on $peer_display with 37.5 + 5.2"
  run_mcp \
    -tool call_remote_tool \
    -timeout 20 \
    -args "{\"peer_id\":\"$peer_id\",\"tool_name\":\"$tool_name\",\"arguments\":{\"a\":37.5,\"b\":5.2}}"

  success "A local MCP call crossed the encrypted P2P mesh and returned a remote result."
  info "The memorable point: connectivity did not imply authorization; policy granted a named capability."
}

command_demo_offline() {
  local fixture
  fixture="$(workshop_root)/fixtures/offline-demo.txt"
  [[ -f "$fixture" ]] || die "Offline fixture is missing: $fixture"

  heading "Offline rehearsal — simulated, never presented as live mesh output"
  while IFS= read -r line || [[ -n "$line" ]]; do
    case "$line" in
      '# '*) heading "${line#\# }" ;;
      '→ '*) info "${line#→ }" ;;
      '✓ '*) success "${line#✓ }" ;;
      *) printf '%s\n' "$line" ;;
    esac
  done < "$fixture"
}

command_demo() {
  local mode="${1:-live}"
  case "$mode" in
    live) command_demo_live ;;
    offline|dry-run) command_demo_offline ;;
    *) die "Demo mode must be 'live' or 'offline'." ;;
  esac
}

command_down() {
  local pid attempt
  if ! node_is_running; then
    warn "Workshop node is not running"
    return 0
  fi

  pid="$(node_pid)"
  info "Sending TERM to workshop sam-node (PID $pid)"
  kill -TERM "$pid"

  attempt=0
  while kill -0 "$pid" 2>/dev/null && [[ "$attempt" -lt 50 ]]; do
    sleep 0.1
    attempt=$((attempt + 1))
  done

  if kill -0 "$pid" 2>/dev/null; then
    warn "Node did not stop within 5 seconds; inspect it before forcing termination."
    return 1
  fi
  success "Workshop node stopped; identity and logs were preserved"
}
