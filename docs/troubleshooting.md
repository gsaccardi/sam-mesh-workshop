# Troubleshooting

Start with:

```bash
./workshop status
tail -n 80 .workshop/sam-data/sam-node.log
```

Never paste the API token, identity database, full logs containing credentials, or corporate OIDC details into a public issue.

## `sam-node` or `mcp-client` is missing

Run:

```bash
./workshop install
./workshop doctor
```

The binaries should appear under `.workshop/bin/`. If GitHub downloads are blocked, ask the facilitator for an approved distribution path; do not fetch binaries from an unofficial mirror.

## Port 8080 is occupied

Find the listener without stopping it:

```bash
lsof -nP -iTCP:8080 -sTCP:LISTEN
```

Stop the owning application if appropriate. The workshop intentionally uses a fixed loopback endpoint so participant commands remain identical. Do not kill an unknown process.

## Browser login does not complete

- Confirm `https://hub.sam-mesh.dev` is reachable in a browser.
- Retry `./workshop join`; enrollment state is project-local.
- If browser callbacks are restricted, run the underlying headless flow:

  ```bash
  .workshop/bin/sam-node \
    --data-dir .workshop/sam-data \
    --headless \
    join https://hub.sam-mesh.dev
  ```

- Ask whether the identity requires administrator approval.

Do not delete the state directory as a first response; its logs usually preserve the useful evidence.

## `up` returns but status says not running

Inspect the log:

```bash
tail -n 120 .workshop/sam-data/sam-node.log
```

Common causes are incomplete enrollment, an unreachable router, a port conflict, or a stale/incompatible identity after switching control planes.

## Discovery returns no `everything` service

Public service availability is not guaranteed.

1. Retry once after 10–20 seconds.
2. Confirm the node log reports router connectivity.
3. Ask the facilitator for a currently observed, trusted peer ID and use it only for this run:

   ```bash
   SAM_REMOTE_PEER_ID='<peer-id>' ./workshop demo live
   ```

4. Continue the learning path with `./workshop demo offline`.

Offline output is deterministic and clearly labeled. It is a rehearsal of the contract, not proof of live connectivity.

## The remote call is denied

A denial can mean the mesh is working correctly: reachability does not imply permission. Capture the error without credentials, confirm the service name, and ask the mesh operator whether the participant's identity is bound to the intended role.

Do not work around a denial by trying arbitrary peers or service names.

## The process does not stop

`./workshop down` sends `TERM` only to the numeric PID in this workshop's state and waits five seconds. If it remains:

```bash
./workshop status
ps -p "$(< .workshop/sam-data/sam-node.pid)" -o pid,command
```

Verify that it is the workshop `sam-node` before taking any stronger action.

