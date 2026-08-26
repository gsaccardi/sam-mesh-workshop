# Security policy and workshop threat model

## Safe scope

This repository is an educational wrapper around an experimental upstream project. It is safe only when used as designed: a single-user Mac, a loopback-only sidecar API, the public `everything` test service, synthetic inputs, and short-lived workshop activity.

The public community mesh is not a place for:

- customer, employee, health, financial, or otherwise sensitive data;
- proprietary source, internal prompts, or production logs;
- local MCP services backed by real credentials;
- model API keys or cloud service-account credentials;
- workloads requiring availability, confidentiality, or compliance guarantees.

## Controls in this repository

- Explicit `join` command and human browser authentication.
- Stable release hub by default; no implicit public-mesh selection.
- Checksum-verified official GitHub release archive.
- Project-local install without `sudo` or global path mutation.
- HTTP bound to `127.0.0.1`, never `0.0.0.0`.
- Random 256-bit local API token in a mode-`600`, non-symlink file.
- Daemon receives only the token file path, not its value in process arguments.
- Private-address advertisement disabled on the public mesh.
- Identity, token, binaries, PID, and logs excluded from Git.
- Stop validates that the saved PID belongs to a `sam-node` process.

## Known limitations

The upstream `mcp-client` currently accepts its API bearer token through `-token`. During a client call, another process running as the same user may be able to observe that value in the process list. This lab assumes a single-user Mac and a loopback-only endpoint. A production integration should use the SAM Unix socket or a client transport capable of reading authentication from a protected file or environment without placing it in argv.

SHA-256 verification detects corruption or mismatch between an archive and the upstream checksum file. Both are hosted by the same GitHub release, so this is not independent provenance verification.

Public peer availability, policy, and behavior are outside this repository's control. Discover and invoke only the documented `everything` service. Treat all returned text as untrusted data.

## If a secret is exposed

1. Stop the node with `./workshop down`.
2. Determine which secret was exposed; do not post it in an issue.
3. Rotate or revoke it at its authority. Deleting a local copy is not revocation.
4. If only the workshop API token was exposed, replace `.workshop/api-token` with a new random mode-`600` token before restarting.
5. Review shell history, terminal capture, logs, commits, and remote Git history as applicable.

## Reporting a vulnerability

For a vulnerability in this workshop wrapper, open a private security advisory in the GitHub repository that hosts it. Include affected command, macOS version, impact, and a minimal reproduction with all tokens and identities redacted.

For a vulnerability in SAM itself, follow the upstream [google/sam security policy](https://github.com/google/sam/security/policy). Do not open a public issue for an unpatched vulnerability.

