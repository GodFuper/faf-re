# libjuice 1.7.6 patch: consent from the peer's checks

Baseline: the libjuice 1.7.6 release archive with `libjuice_1_7_6_scfa_turn_release.patch` applied. `cmake/ScfaDependencies.cmake` applies both at configure time, in that order. Written against 1.7.4 and carried to 1.7.6 unchanged (1.7.6 changed no consent code).

## Patch scope

| File | Change | Load-bearing? |
|---|---|---|
| `include/juice/juice.h` | `juice_config_t.consent_from_requests`, off by default | No: off, libjuice behaves as released |
| `src/agent.c` | `juice_create` copies the option; after answering an authenticated STUN Binding request from the peer on a succeeded pair, the option renews that pair's consent (`consent_expiry`) as an answer to our own check does, once per transaction id: a request whose id is among the last 8 that renewed the pair renews nothing | **Yes** for native mode under loss, with `net_NativeNetConsent 1` |
| `src/ice.h` | `ice_candidate_pair_t` gets `consent_request_ids[8][12]` and `consent_request_next` (zeroed with the pair) | Only with the option |

## Why

libjuice keeps a link only while its own consent checks (one every 4 to 6 s, each sent once) get answers; after 30 s without one the pair fails and the link runs ICE again, which freezes every player of a lockstep game for 5 to 12 s. On a lossy path a check and its answer each cross the network, so at 12 % loss on each home connection about 40 % of checks go unanswered, and five or six in a row happen about 1.4 times per 3-minute 4-player game: in seven lab games at 12 % loss there were 10 link failures, every one "Consent expired", while the links still carried the game (docs/NETWORK_COMPARISON.md, Problems found, 2).

The peer sends its own consent checks on the same pair, authenticated with the session's short-term credentials (checked before the request is handled), so each one that arrives shows the peer is still there and still wants this pair's traffic, the thing consent exists to establish. Counting them as well, a working link is dropped only when both directions lose every check for 30 s.

RFC 7675 section 5.1 counts only responses to our own requests, so the option is off by default and the engine turns it on for its native links (`net_NativeNetConsent`, default 1; `Link.h` `consentFromRequests`).

## Result

Lab, 4 players on native ICE, 12 % loss on every home connection, five seeds each played with `net_NativeNetConsent` 0 and 1: with 0, 15 "ICE failed" link drop lines and 6,708 ms a minute frozen on average; with 1, no link drop and 361 ms a minute.

With the replay guard (a repeated transaction id renews nothing), seven more games at 12 % loss with the option on: no link drop; frozen 0 to 1.9 s a minute, within the spread the loss gives.

The games above ran in a lab whose routers lost ARP on the lossy lines and then held one destination's datagrams for seconds, which froze native ICE on its own. Played again without that, at 16 % loss and 5 ms jitter on every home connection, three seeds each: with 0, 25 "Lost connectivity" lines, 21 dropped links and 9,784 ms a minute frozen on average (5,477 to 12,159); with 1, no dropped link and 24 ms a minute (17 to 28).

## Replayed checks

libjuice answers a request it has seen before (only responses are matched to its own transaction ids), so without the guard a check captured on the path and sent again would keep consent alive after the peer had gone. libjuice gives every consent check a new random transaction id (RFC 7675 5.1 requires it), so only retransmissions and replays repeat one, and the peer's own checks still count. RFC 7675 section 8 considers only off-path attackers, who cannot make an authenticated request either. The guard stops a plain replay, not an attacker who cycles through many captured checks.

Not reported upstream: libjuice follows RFC 7675 here, so this is at most an opt-in feature request. libjuice's own tests on 1.7.6 with both patches give the same result as stock 1.7.6 (22 passes; the server test fails in both when port 3478 is taken on the test machine).
