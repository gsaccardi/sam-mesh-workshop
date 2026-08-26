# Participant workshop

## The mission

You have 60 minutes to make a tool on another machine feel local—without publishing that tool to the internet and without placing mesh credentials inside an agent.

This lab uses the stable public community hub at `hub.sam-mesh.dev`. It is a shared environment. Use only the public `everything` test service and non-sensitive inputs.

## Learning objectives

After the lab, you should be able to:

- distinguish the SAM control plane, router, node, and MCP service;
- describe why connectivity and authorization are separate decisions;
- enroll and run a node on macOS;
- discover a named remote capability and call it through the local MCP endpoint;
- identify what would change for a self-hosted production mesh.

## Schedule

| Time | Activity | Evidence |
|---:|---|---|
| 0–8 min | Frame the problem | You can draw the four components |
| 8–18 min | Prepare and enroll | Your Mac holds a cryptographic node identity |
| 18–28 min | Inspect the local boundary | The local MCP tools are visible |
| 28–42 min | Discover and invoke | `37.5 + 5.2` returns `42.7` remotely |
| 42–52 min | Capability exercise | You can predict allow vs deny |
| 52–60 min | Debrief | You can state when SAM is—and is not—a fit |

## Lab 0 — Build the mental model

SAM is an overlay network for agents. In this lab:

- the **control plane** maps a human login to a cryptographic identity and distributes policy;
- **routers** help peers bootstrap, relay, and reach one another;
- your local **sam-node** is the authenticated mesh member and exposes a loopback MCP interface;
- an MCP **service** on another peer owns the tool we will call.

The key sentence is: **network membership creates a route, not permission**. SAM documents a default-deny posture; services require an explicit capability in the caller's Biscuit token.

Checkpoint: explain why exposing a tool with a public HTTP URL would create a different trust boundary.

## Lab 1 — Prepare your Mac

From the repository root:

```bash
./workshop doctor
```

`sam-node` and `mcp-client` may be warnings on the first run. Install the official release locally:

```bash
./workshop install
./workshop doctor
```

What the installer does:

1. resolves the latest `google/sam` GitHub release;
2. selects the Darwin archive for `arm64` or `x86_64`;
3. downloads the release checksum and verifies SHA-256;
4. copies two binaries to ignored `.workshop/bin/`.

It does not use `sudo`, Homebrew, Docker, or `curl | bash`.

Checkpoint: `doctor` shows both SAM binaries and an available TCP port 8080.

## Lab 2 — Join deliberately

```bash
./workshop join
```

Complete the browser login. This is intentionally a human step: enrollment establishes who this node is. The identity database stays under `.workshop/sam-data/`, outside Git.

> [!CAUTION]
> The public hub is open to other participants. Never expose internal tools, credentials, private prompts, customer data, or proprietary source code during this workshop.

Checkpoint: the command ends with `Successfully joined the Sovereign Agent Mesh!`.

## Lab 3 — Start the local boundary

```bash
./workshop up
./workshop status
```

The wrapper makes three security-relevant choices:

- it binds HTTP to `127.0.0.1:8080`, not all network interfaces;
- it supplies the daemon token from a mode-`600` file, not a command-line secret;
- it disables advertising private addresses on the public mesh.

The daemon writes its PID and logs into `.workshop/sam-data/`.

Checkpoint: status reports `Running` and gives the local MCP endpoint.

## Lab 4 — Cross the mesh

```bash
./workshop demo live
```

Read each of the four stages rather than treating the script as magic:

### 1. Local MCP contract

The client lists tools on `http://127.0.0.1:8080/mcp`. These are control-plane tools supplied by the local node, such as mesh inspection, service discovery, and remote invocation.

### 2. Mesh visibility

`get_mesh_info` asks the local node about connected and known peers. The agent still talks only to localhost.

### 3. Capability discovery

The sidecar discovers an MCP service named `everything`, selects a peer, and asks that peer for tool schemas. Provider identity can change between runs; the service name is the durable abstraction.

### 4. Remote execution

The client invokes `everything.get-sum` with `37.5` and `5.2`. The expected response is `42.7`.

If discovery finds no provider, retry once. Then use:

```bash
./workshop demo offline
```

The fallback teaches the call sequence but is prominently labeled simulated.

Checkpoint: identify which hop used MCP, which used the P2P mesh, and where authorization was evaluated.

## Lab 5 — Reason about capabilities

Open [examples/policy.json](examples/policy.json). It is an illustrative **self-hosted control-plane** policy, not something to apply to the public hub.

For each proposed request, predict the outcome before discussing it:

| Caller | Target | Service | Prediction |
|---|---|---|---|
| `group:workshop-attendees` | `role:workshop-provider` | `mcp://everything` | Allow |
| `group:workshop-attendees` | `role:workshop-provider` | `mcp://payroll` | Deny |
| `group:workshop-attendees` | `role:database-provider` | `mcp://everything` | Deny |
| an unbound identity | any peer | `mcp://everything` | Deny |

Now add destination-local attenuation from [examples/node-policy.yaml](examples/node-policy.yaml): it denies one identity even if the control plane granted a broader role. This illustrates defense in depth—the destination can narrow access, but cannot manufacture a missing central capability.

## Clean finish

```bash
./workshop down
```

This stops only the node identified by this workshop's PID file. It preserves identity, token, and logs so the workshop can be repeated. Runtime state is ignored by Git.

## Debrief

SAM is interesting when agents and tools span laptops, clouds, clusters, or edge devices; direct network reachability is awkward; and named, cryptographically enforced capabilities are more appropriate than broad network access.

It may be unnecessary for one process calling local tools, a conventional service behind an existing gateway, or a team not prepared to operate identity and policy infrastructure. A secure mesh removes some complexity from agents by moving it into a platform—someone still owns that platform.

Take-home question: what is the smallest capability one of your real agents needs, and which component should be allowed to grant it?

