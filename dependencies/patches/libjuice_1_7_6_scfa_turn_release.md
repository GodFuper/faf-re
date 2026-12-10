# libjuice 1.7.6 patch: release TURN allocations on destroy

Baseline: the libjuice 1.7.6 release archive (`dependencies/libjuice`, pinned by SHA256 in `cmake/ScfaDependencies.cmake`). `cmake/ScfaDependencies.cmake` applies the patch at configure time. Written against 1.7.4 and carried to 1.7.6 unchanged: 1.7.6 still keeps the allocation (see Upstream).

## Patch scope

| File | Change | Load-bearing? |
|---|---|---|
| `src/agent.c` | `agent_destroy` sends a TURN Refresh with LIFETIME 0 for every relay entry that holds an allocation, before it stops the connection (`agent_release_turn_allocations`) | **Yes** for FAF's TURN servers: without it each allocation stays there until it expires |

## Why

Issue #325. When an agent was destroyed, libjuice freed its own state but never told the TURN server, so every allocation stayed until `TURN_LIFETIME` (10 minutes, `src/agent.h`) ran out. Every native link that closes or restarts destroys its agent (`src/netlink/Link.cpp`, `DestroyAgentLocked`), so a game left one allocation per relayed peer behind, plus one for every restart.

RFC 8656 section 7 deletes an allocation with a Refresh whose LIFETIME is 0. The request reuses the entry's credentials, as the regular Refresh does, and gets a new transaction id, so its answer can't be taken for the entry's own refresh. Nothing waits for the answer: the agent is going away. If the server answers with a stale nonce (438), the allocation expires as before.

## Upstream

libjuice 1.7.6 still keeps the allocation. Against coturn with a per-user quota of 2, five agents created and destroyed one after another: stock 1.7.6 gave the first two a relayed candidate and refused the other three (486 Allocation Quota Reached); with this patch all five got one and coturn logged ten deletions.

The same fix is open upstream as libjuice PR #383 (issue #384; the maintainer's own issue #348 asks for it too), with review changes requested: reuse `agent_send_turn_allocate_request` with a lifetime parameter and send from the block of `conn_destroy`. A version in that shape gave the same five of five and the same libjuice test results as stock. When #383 or an equivalent lands in a release, this patch goes.
