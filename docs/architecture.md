# Architecture and trust boundaries

## Components

| Component | Responsibility | Trust observation |
|---|---|---|
| `sam-control-plane` | Identity mapping, enrollment, token issuance, policy distribution | Defines capabilities; it is not the agent harness |
| `sam-router` | libp2p bootstrap, relay, and routing support | Provides reachability, not blanket application permission |
| `sam-node` | Mesh membership, local MCP API, discovery, P2P transport, authorization | One local boundary for agents on a host |
| MCP service | Implements a named tool such as `everything.get-sum` | Destination retains a local attenuation boundary |
| Agent / client | Lists and invokes tools through localhost | Does not need direct knowledge of remote addresses |

## Enrollment sequence

```mermaid
sequenceDiagram
    actor Human
    participant Node as sam-node (Mac)
    participant CP as control plane
    participant IdP as OIDC provider

    Human->>Node: sam-node join
    Node->>CP: discover enrollment configuration
    Node->>Human: open browser authorization
    Human->>IdP: authenticate and consent
    IdP-->>Node: authorization result
    Node->>CP: enroll node
    CP-->>Node: cryptographic mesh identity / capabilities
    Node->>Node: persist in ignored local state
```

Enrollment is separated from runtime because identity creation deserves an explicit human decision.

## Remote tool-call sequence

```mermaid
sequenceDiagram
    participant C as MCP client / agent
    participant L as local sam-node
    participant M as mesh routers
    participant R as remote sam-node
    participant T as remote MCP service

    C->>L: list tools (loopback + local API token)
    L-->>C: discovery and invocation tools
    C->>L: discover service type=mcp, name=everything
    L->>M: locate authorized providers
    M-->>L: provider candidates
    L-->>C: service record + peer ID
    C->>L: call_remote_tool(peer, everything.get-sum)
    L->>R: authenticated P2P stream + capability proof
    R->>R: evaluate baseline and local policy
    R->>T: MCP tools/call
    T-->>R: 42.7
    R-->>L: result
    L-->>C: MCP result
```

The exact internal exchange evolves with SAM. The stable concepts for this workshop are local MCP integration, mesh discovery, authenticated P2P transport, and destination-side authorization.

## Data and secrets

| Material | Location in this workshop | Committed? |
|---|---|---|
| SAM binaries | `.workshop/bin/` | No |
| Node identity database | `.workshop/sam-data/` | No |
| Local API bearer token | `.workshop/api-token`, mode `600` | No |
| PID and logs | `.workshop/sam-data/` | No |
| Policy examples | `examples/` | Yes; contain no credentials |

The node daemon receives its API token by file path. The current upstream `mcp-client` accepts the token as a command-line flag, so it may be briefly visible to same-host process inspection during client calls. This is acceptable only for this single-user, loopback workshop setup; see [SECURITY.md](../SECURITY.md) for production implications.

## Production delta

This workshop proves a capability, not production readiness. A real deployment needs at least:

- a self-hosted or explicitly governed control plane and routers;
- reviewed roles, bindings, service namespaces, and destination attenuation;
- workload identity rather than interactive participant enrollment;
- token rotation, revocation, audit retention, and incident response;
- availability objectives, relay capacity, upgrade policy, and observability;
- a threat model for the tools and model endpoints carried by the mesh.

Authoritative details belong to the [current upstream documentation](https://sam-mesh.dev/docs/), especially the [policy reference](https://sam-mesh.dev/docs/development/policy/) and [agent architecture](https://sam-mesh.dev/docs/user/running-agents/).

