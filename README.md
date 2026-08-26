# SAM Mesh Workshop

[![CI](https://github.com/gsaccardi/sam-mesh-workshop/actions/workflows/ci.yml/badge.svg)](https://github.com/gsaccardi/sam-mesh-workshop/actions/workflows/ci.yml)

A polished, 60-minute hands-on introduction to the [Sovereign Agent Mesh](https://sam-mesh.dev/): connect a Mac to a public mesh, discover a remote MCP service, and invoke a tool through a local zero-trust gateway.

This repository is designed for live teaching. The happy path is one memorable command at each stage, presenter failure modes are documented, and an honest offline rehearsal keeps the story moving when a venue network does not.

<p align="center">
  <img src="assets/workshop-preview.gif" alt="Animated terminal preview of the four-stage SAM Mesh workshop offline rehearsal" width="960">
</p>

<p align="center"><em>Deterministic offline rehearsal shown above; the live lab performs the same flow against the SAM community mesh.</em></p>

> [!IMPORTANT]
> This is an independent educational workshop, not an official Google project. SAM itself is experimental and [not an officially supported Google product](https://github.com/google/sam#disclaimer). Use public meshes only with non-sensitive workshop data.

## What participants will prove

By the end, every participant can explain and demonstrate that:

1. an agent can use one local MCP endpoint while capabilities live on other peers;
2. peer discovery and NAT traversal belong to the mesh, not the agent harness;
3. joining a network does not expose tools—authorization is default-deny and capability-scoped;
4. a remote MCP invocation can look like an ordinary local tool call.

```mermaid
flowchart LR
    A["Agent / MCP client"] -->|"localhost:8080 · bearer token"| N["sam-node on your Mac"]
    N -->|"authenticated libp2p"| R(("SAM mesh"))
    R --> P["remote peer"]
    P --> T["everything.get-sum"]

    CP["control plane"] -. "identity + policy" .-> N
    CP -. "identity + policy" .-> P
```

## Fastest start

Requirements: macOS (Apple Silicon or Intel), a browser, and internet access. You do **not** need Docker, Go, Python, an LLM API key, or global administrator access.

```bash
git clone <your-repository-url>
cd sam-mesh-workshop

./workshop doctor
./workshop install
./workshop join       # one-time browser login
./workshop up
./workshop demo live
./workshop down
```

Rehearsing on a train or behind a restrictive firewall?

```bash
./workshop demo offline
```

Offline mode is visibly labeled `simulated`; it never implies that recorded output is a live mesh response.

## Workshop materials

| Audience | Start here | Purpose |
|---|---|---|
| Participant | [WORKSHOP.md](WORKSHOP.md) | The complete lab, checkpoints, and reflection prompts |
| Facilitator | [FACILITATOR_GUIDE.md](FACILITATOR_GUIDE.md) | Run of show, talk track, preflight, and recovery paths |
| Technical reader | [Architecture](docs/architecture.md) | Components, trust boundaries, and call sequence |
| Security reviewer | [SECURITY.md](SECURITY.md) | Threat model and safe public-mesh practices |
| Anyone blocked | [Troubleshooting](docs/troubleshooting.md) | Symptom-oriented recovery guide |

## The deliberately small command surface

```text
./workshop doctor        # prerequisites and port conflicts
./workshop install       # checksum-verified binaries in .workshop/bin
./workshop join          # explicit, human-controlled enrollment
./workshop up            # background node, loopback API, file-backed token
./workshop demo live     # local tools → mesh info → discovery → remote call
./workshop demo offline  # deterministic presenter rehearsal
./workshop status        # process and state locations
./workshop down          # graceful stop; preserves identity
```

All runtime material lives in ignored `.workshop/` state. The installer downloads the official `google/sam` release archive and its GoReleaser checksum, verifies SHA-256, and installs only `sam-node` and `mcp-client` locally.

## Quality bar

The repository has dependency-free tests, Bash syntax checks, a pinned-permission GitHub Actions workflow, least-privilege defaults, no checked-in credentials, and facilitator guidance for both live and offline delivery.

```bash
make check
```

The terminal preview is reproducible on macOS rather than being an opaque screen recording:

```bash
make preview
```

## Upstream references

- [SAM documentation](https://sam-mesh.dev/docs/)
- [Official quick start](https://sam-mesh.dev/docs/quickstart/)
- [Testnet validation tutorial](https://sam-mesh.dev/docs/development/testnet-validation/)
- [Policy and authorization reference](https://sam-mesh.dev/docs/development/policy/)
- [google/sam source repository](https://github.com/google/sam)

Workshop content last reviewed against upstream on **2026-08-26**.

## License

Workshop code and prose are available under the [MIT License](LICENSE). SAM is a separate Apache-2.0-licensed upstream project; downloading its binaries does not change this repository's license.
