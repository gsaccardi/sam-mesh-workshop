#!/usr/bin/env bash

# Shared helpers. This file is sourced by the CLI and tests.

workshop_root() {
  if [[ -n "${WORKSHOP_ROOT:-}" ]]; then
    printf '%s\n' "$WORKSHOP_ROOT"
  else
    cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P
  fi
}

state_dir() {
  printf '%s\n' "${SAM_WORKSHOP_STATE_DIR:-$(workshop_root)/.workshop}"
}

node_data_dir() {
  printf '%s/sam-data\n' "$(state_dir)"
}

api_token_file() {
  printf '%s/api-token\n' "$(state_dir)"
}

control_plane_url() {
  # hub tracks released SAM binaries and is the less surprising workshop target.
  printf '%s\n' "${SAM_CONTROL_PLANE_URL:-https://hub.sam-mesh.dev}"
}

mcp_url() {
  # Fixed on purpose: every participant uses the same loopback-only endpoint.
  printf '%s\n' "http://127.0.0.1:8080/mcp"
}

sidecar_url() {
  local url
  url="$(mcp_url)"
  printf '%s\n' "${url%/mcp}"
}

supports_color() {
  [[ -t 1 && -z "${NO_COLOR:-}" && "${TERM:-dumb}" != "dumb" ]]
}

paint() {
  local code="$1"
  shift
  if supports_color; then
    printf '\033[%sm%s\033[0m' "$code" "$*"
  else
    printf '%s' "$*"
  fi
}

info() {
  printf '%s %s\n' "$(paint '36;1' '→')" "$*"
}

success() {
  printf '%s %s\n' "$(paint '32;1' '✓')" "$*"
}

warn() {
  printf '%s %s\n' "$(paint '33;1' '!')" "$*" >&2
}

fail() {
  printf '%s %s\n' "$(paint '31;1' '✗')" "$*" >&2
}

die() {
  fail "$*"
  exit 1
}

heading() {
  printf '\n%s\n' "$(paint '1' "$*")"
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || die "Required command '$1' was not found."
}

sam_node_bin() {
  local local_bin
  local_bin="$(state_dir)/bin/sam-node"
  if [[ -n "${SAM_NODE_BIN:-}" ]]; then
    printf '%s\n' "$SAM_NODE_BIN"
  elif [[ -x "$local_bin" ]]; then
    printf '%s\n' "$local_bin"
  elif command -v sam-node >/dev/null 2>&1; then
    command -v sam-node
  else
    return 1
  fi
}

mcp_client_bin() {
  local local_bin
  local_bin="$(state_dir)/bin/mcp-client"
  if [[ -n "${MCP_CLIENT_BIN:-}" ]]; then
    printf '%s\n' "$MCP_CLIENT_BIN"
  elif [[ -x "$local_bin" ]]; then
    printf '%s\n' "$local_bin"
  elif command -v mcp-client >/dev/null 2>&1; then
    command -v mcp-client
  else
    return 1
  fi
}

ensure_private_token() {
  local token_file
  token_file="$(api_token_file)"
  mkdir -p "$(dirname "$token_file")"

  if [[ -L "$token_file" ]]; then
    die "Refusing to use symlinked token file: $token_file"
  fi

  if [[ ! -s "$token_file" ]]; then
    require_command openssl
    (umask 077 && openssl rand -hex 32 > "$token_file")
  fi
  chmod 600 "$token_file"
}

read_api_token() {
  local token_file token
  token_file="$(api_token_file)"
  [[ -f "$token_file" && ! -L "$token_file" ]] || return 1
  IFS= read -r token < "$token_file"
  [[ -n "$token" ]] || return 1
  printf '%s\n' "$token"
}

node_pid() {
  local pid_file pid
  pid_file="$(node_data_dir)/sam-node.pid"
  [[ -f "$pid_file" ]] || return 1
  IFS= read -r pid < "$pid_file"
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  printf '%s\n' "$pid"
}

node_is_running() {
  local pid command_line
  pid="$(node_pid 2>/dev/null)" || return 1
  kill -0 "$pid" 2>/dev/null || return 1
  command_line="$(ps -p "$pid" -o command= 2>/dev/null || true)"
  [[ "$command_line" == *sam-node* ]]
}

extract_peer_id_for_service() {
  local service_name="$1"
  local input_line
  while IFS= read -r input_line; do
    if [[ "$input_line" == *"\"srv_name\":\"$service_name\""* ]]; then
      printf '%s\n' "$input_line" | sed -nE 's/.*"peer_id":"([^"]+)".*/\1/p'
      return 0
    fi
  done
  return 1
}

redact_peer_id() {
  local peer_id="$1"
  if [[ ${#peer_id} -le 16 ]]; then
    printf '%s\n' "$peer_id"
  else
    printf '%s…%s\n' "${peer_id:0:10}" "${peer_id: -6}"
  fi
}
