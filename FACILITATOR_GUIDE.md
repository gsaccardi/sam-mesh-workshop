# Facilitator guide

## The one-sentence story

“My agent calls localhost; SAM discovers an authorized peer, opens an authenticated P2P path, and invokes a named capability—without publishing the remote tool.”

Keep returning to that sentence. The workshop is about a trust boundary, not impressive arithmetic.

## Before the session

### One week before

- Confirm colleagues can authenticate to the selected public hub.
- Share the repository and ask participants to run `./workshop doctor`.
- Ask corporate network owners whether outbound HTTPS, QUIC/UDP, or arbitrary P2P traffic is restricted.
- Make the public-mesh data rule explicit in the invitation.

### One day before

Run the complete path on the exact Mac and network used to present:

```bash
make check
./workshop doctor
./workshop install
./workshop join
./workshop up
./workshop demo live
./workshop down
```

Then rehearse the fallback:

```bash
./workshop demo offline
```

Do not depend on a peer ID captured during rehearsal; peer IDs and providers can change.

### Fifteen minutes before

- Increase terminal font size and hide notifications.
- Open this guide, [WORKSHOP.md](WORKSHOP.md), and a terminal at the repo root.
- Run `./workshop up` and `./workshop status`.
- Run a live demo once. Stop and restart if you need to prove repeatability.
- Keep offline mode ready in shell history.

## Run of show

| Minute | Facilitation | Command / artifact |
|---:|---|---|
| 0 | State the problem: tools are scattered; public exposure is risky | README architecture diagram |
| 4 | Define control plane, router, node, service | [Architecture](docs/architecture.md) |
| 8 | Pair participants for setup | `./workshop doctor` |
| 12 | Explain verified local install | `./workshop install` |
| 18 | Pause for human enrollment | `./workshop join` |
| 23 | Point out loopback and token-file choices | `./workshop up` |
| 28 | Narrate all four demo stages | `./workshop demo live` |
| 40 | Separate route from permission | [Policy exercise](WORKSHOP.md#lab-5--reason-about-capabilities) |
| 51 | Discuss fit and operational ownership | Debrief prompts below |
| 58 | Stop nodes and state next action | `./workshop down` |

## Live demo narration

Before pressing Enter, ask the room to watch one invariant: every client command targets `127.0.0.1`.

At stage 1 say: “This is the agent's entire integration surface. These tools belong to its local gateway.”

At stage 2 say: “The node has a changing network view; the harness does not maintain peer connections.”

At stage 3 say: “We select a capability by service name. The mesh returns a currently available provider.”

At stage 4 say: “The sum is intentionally boring. The interesting output is evidence that a policy-gated remote execution looked local.”

## Failure decision tree

```mermaid
flowchart TD
    A["Live demo failed"] --> B{"Local node running?"}
    B -->|No| C["workshop status → logs → up"]
    B -->|Yes| D{"Discovery returned services?"}
    D -->|No| E["Retry once; check venue network"]
    D -->|Yes| F{"everything service present?"}
    F -->|No| G["Use supplied peer ID only if trusted"]
    F -->|Yes| H["Inspect authorization error"]
    C --> I["If not fixed in 2 minutes: offline mode"]
    E --> I
    G --> I
    H --> I
```

Timebox recovery to two minutes. The learning goal is the architecture; watching a presenter debug Wi‑Fi is not a useful distributed-systems lab. Say plainly: “The following output is our deterministic rehearsal, not a live mesh response,” then run `./workshop demo offline`.

## Questions worth asking

- Which credentials exist in the agent process? Which remain outside it?
- What does a destination learn about the caller?
- How does default-deny change service onboarding?
- What happens when the selected provider disappears mid-call?
- Which team would own control-plane availability and policy review?
- When is an existing API gateway or service mesh the simpler choice?

## Crisp answers to likely questions

**Is SAM a VPN?** It is analogous to a private overlay, but is designed around agent-to-agent tool and inference capabilities rather than broad host-to-host access.

**Does discovery grant access?** No. Discovery, routing, and authorization are distinct. A peer can be reachable while a service call is denied.

**Why Biscuit tokens?** They carry cryptographically verifiable facts and can be evaluated locally. SAM maps OIDC identity and policy into those capability facts.

**Is the public hub production infrastructure?** No workshop should make that claim. It is a community mesh useful for learning. Production evaluation should include a self-hosted control plane, explicit policies, monitoring, revocation, and incident procedures.

**Why no AI model in this lab?** Removing the model makes the network capability observable and deterministic. Once an MCP-aware agent replaces `mcp-client`, the boundary is the same.

## Success criteria

The session succeeded if participants can redraw the call path, explain why joining alone exposes nothing, and name one appropriately narrow capability from their own work. A successful `42.7` is supporting evidence, not the objective.

