---
component: rpc
path: src/rpc/
owned_paths: ["src/rpc/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "core_rpc_server.cpp::core_rpc_server::on_send_raw_tx"
  - "core_rpc_server.cpp::core_rpc_server::on_submitblock"
  - "core_rpc_server.cpp::core_rpc_server::on_get_output_distribution"
  - "core_rpc_server.cpp::core_rpc_server::on_get_blocks"
  - "core_rpc_server.h::core_rpc_server"
  - "rpc_handler.cpp::RpcHandler::get_output_distribution"
  - "daemon_handler.h::DaemonHandler"
  - "zmq_server.h::ZmqServer"
risk:
  inflation:           {sev: none, like: rare, conf: high}
  double_spend:        {sev: none, like: rare, conf: high}
  chain_split:         {sev: none, like: rare, conf: high}
  consensus_dos:       {sev: med,  like: poss, conf: med}
  theft_keycompromise: {sev: none, like: rare, conf: high}
  privacy_leak:        {sev: med,  like: poss, conf: high}
  rpc_wallet_rce_dos:  {sev: high, like: likely, conf: high}
---

## 1. Purpose

`src/rpc/` implements the daemon's remote procedure call surface: an HTTP/JSON server (`core_rpc_server`), a ZMQ REP/PUB server (`ZmqServer` + `DaemonHandler`), and shared infrastructure (request/response definitions, argument parsing, bootstrap-daemon proxy, output-distribution cache). It provides the primary programmatic interface by which wallets, pools, explorers, and operators query blockchain state and submit transactions and mined blocks. The layer delegates all read access to `cryptonote_core` and all validation to the same component; it owns no consensus logic of its own.

## 2. Key files & symbols

| File | Symbol | Role | path:line |
|---|---|---|---|
| `core_rpc_server.h` | `core_rpc_server` | Main HTTP RPC class; owns the URI dispatch map and all `on_*` handler methods | core_rpc_server.h:54 |
| `core_rpc_server.cpp` | `on_send_raw_tx` | Accepts a hex-encoded transaction blob from any remote client, runs optional sanity check and `handle_incoming_tx`, then relays | core_rpc_server.cpp:1225 |
| `core_rpc_server.cpp` | `on_submitblock` | Accepts a hex block blob, parses it, size-checks it, and calls `handle_block_found` | core_rpc_server.cpp:2148 |
| `core_rpc_server.cpp` | `on_get_output_distribution` | Iterates caller-supplied `amounts` vector, calls `RpcHandler::get_output_distribution` for each, potentially scanning the full chain per amount | core_rpc_server.cpp:3279 |
| `core_rpc_server.cpp` | `on_get_blocks` | Binary sync endpoint; serves up to `COMMAND_RPC_GET_BLOCKS_FAST_MAX_BLOCK_COUNT` blocks plus pool snapshot to callers | core_rpc_server.cpp:531 |
| `core_rpc_server_commands_defs.h` | all `COMMAND_RPC_*` | Request/response struct definitions for all ~60 RPC commands; includes `decompress_integer_array` with varint decode loop | core_rpc_server_commands_defs.h:58–72 |
| `rpc_handler.h` / `rpc_handler.cpp` | `RpcHandler::get_output_distribution` | Static method with a process-wide cache for amount-0 (RingCT) distribution; uses a 10-block reorg rollback | rpc_handler.cpp:27 |
| `daemon_handler.h` | `DaemonHandler` | ZMQ-facing handler class, mirrors most HTTP endpoints; implements `RpcHandler::handle(string&&)` | daemon_handler.h:50 |
| `zmq_server.h` | `ZmqServer` | ZMQ context, REP socket (RPC), PUB socket, relay socket | zmq_server.h:50 |
| `zmq_pub.h` | `zmq_pub` | Publishes chain-main, txpool-add, and miner-data events to ZMQ subscribers | zmq_pub.h:55 |
| `bootstrap_daemon.h` | `bootstrap_daemon` | HTTP client proxy: when local node is unsynced, forwards requests to a remote daemon | bootstrap_daemon.h:20 |
| `rpc_args.h` | `rpc_args` | Parses and holds bind-IP, login, SSL, disable-rpc-ban options | rpc_args.h:43 |
| `zmq_restricted_methods.h` | `is_blocked_in_restricted_mode` | Determines whether a ZMQ method name is disallowed in restricted mode | zmq_restricted_methods.h:40 |

## 3. Public surface / entry points

**HTTP server** (`core_rpc_server`, which extends `epee::http_server_impl_base`):

Binary endpoints (portoscoped, no auth by default):
- `GET/POST /get_blocks.bin` → `on_get_blocks` (core_rpc_server.h:97)
- `GET/POST /get_blocks_by_height.bin` → `on_get_blocks_by_height` (core_rpc_server.h:99)
- `GET/POST /get_hashes.bin` → `on_get_hashes` (core_rpc_server.h:101)
- `GET/POST /get_o_indexes.bin` → `on_get_indexes` (core_rpc_server.h:103)
- `GET/POST /get_outs.bin` → `on_get_outs_bin` (core_rpc_server.h:104)
- `GET/POST /get_output_distribution.bin` → `on_get_output_distribution_bin` (core_rpc_server.h:135)

JSON endpoints open to all callers (no `!m_restricted` guard):
- `/get_height`, `/get_transactions`, `/is_key_image_spent`, `/send_raw_transaction`, `/get_transaction_pool`, `/get_transaction_pool_hashes`, `/get_transaction_pool_stats`, `/get_info`, `/get_limit`, `/get_outs`, `/get_public_nodes` (core_rpc_server.h:95–133)

JSON endpoints restricted to non-restricted mode (`MAP_URI_AUTO_JON2_IF`, `!m_restricted`):
- `/start_mining`, `/stop_mining`, `/mining_status`, `/save_bc`, `/get_peer_list`, `/set_log_*`, `/set_bootstrap_daemon`, `/stop_daemon`, `/get_net_stats`, `/set_limit`, `/out_peers`, `/in_peers`, `/update`, `/pop_blocks` (core_rpc_server.h:111–136)

JSON-RPC endpoint `/json_rpc` dispatches ~30 named methods including `submit_block`, `get_block_template`, `get_miner_data`, `get_output_distribution`, `flush_txpool`, `get_coinbase_tx_sum`, `relay_tx`, `pop_blocks` (unrestricted variants), `set_bans`, `flush_cache` (core_rpc_server.h:137–179).

**ZMQ server** (`ZmqServer` / `DaemonHandler`): REP socket on configurable address/port; mirrors most of the above endpoints. Restricted mode enforced via `is_blocked_in_restricted_mode` (zmq_restricted_methods.h:40). PUB socket publishes `chain_main`, `txpool_add`, and `miner_data` topics (zmq_pub.h:91–101).

**Configuration entry points** (`rpc_args`): `--rpc-bind-port`, `--rpc-restricted-bind-port`, `--restricted-rpc`, `--rpc-login`, `--rpc-ssl*`, `--disable-rpc-ban`, `--rpc-max-connections*` (rpc_args.h:54–70; core_rpc_server.h:58–73).

## 4. Inbound relations

| From | Symbol called | Caller file:line |
|---|---|---|
| `daemon/daemon.cpp` | `core_rpc_server::init`, `core_rpc_server::run` | (daemon startup, outside src/rpc/) |
| `daemon/daemon.cpp` | `ZmqServer::init_rpc`, `ZmqServer::run` | (daemon startup) |
| `wallet/wallet2.cpp` | HTTP calls to all read endpoints (`/get_blocks.bin`, `/get_transactions`, etc.) | (wallet sync, outside src/rpc/) |
| `cryptonote_core/cryptonote_core.cpp` | `zmq_pub::send_chain_main`, `send_txpool_add`, `send_miner_data` | (event publication hooks injected at startup) |

## 5. Outbound relations

**CMake `target_link_libraries`** (CMakeLists.txt:118–173):
- `rpc` links: `rpc_base`, `common`, `cryptonote_core`, `cryptonote_protocol`, `net`, `version`
- `daemon_rpc_server` links: `rpc`, `rpc_pub`, `cryptonote_core`, `cryptonote_protocol`, `daemon_messages`, `serialization`, `wire-json`, `libzmq`

**Key `#include` relationships** (core_rpc_server.cpp:38–59):
- `cryptonote_core/cryptonote_core.h` — all state reads and validation calls (`handle_incoming_tx`, `handle_block_found`, `get_output_distribution`, etc.)
- `cryptonote_core/tx_sanity_check.h` — `tx_sanity_check()` called on raw tx before pool submission (core_rpc_server.cpp:1263)
- `p2p/net_node.h` — P2P ban and peer-list operations
- `cryptonote_protocol/cryptonote_protocol_handler.h` — `relay_transactions`
- `rpc/rpc_args.h`, `rpc/rpc_handler.h` — shared arg parsing and distribution cache

## 6. Key data structures

| Type | Owner / defined in | Role / boundary notes |
|---|---|---|
| `COMMAND_RPC_GET_BLOCKS_FAST::request` | `core_rpc_server_commands_defs.h` | Carries attacker-supplied `start_height`, `block_ids`, `max_block_count`, `prune`, `no_miner_tx` |
| `COMMAND_RPC_GET_OUTPUT_DISTRIBUTION::request` | `core_rpc_server_commands_defs.h` | Carries attacker-supplied `amounts` vector, `from_height`, `to_height`; each amount drives a full DB scan |
| `COMMAND_RPC_SEND_RAW_TX::request` | `core_rpc_server_commands_defs.h` | Carries `tx_as_hex` — raw attacker-controlled transaction blob |
| `COMMAND_RPC_SUBMITBLOCK::request` | `core_rpc_server_commands_defs.h` | Carries hex block blob — attacker-controlled |
| `output_distribution_data` | `rpc_handler.h:45` | Cached distribution vector; shared process-wide static with a mutex |
| `rpc_args` | `rpc_args.h:43` | Holds parsed bind IP, login credentials, SSL options, `disable_rpc_ban` flag |
| `bootstrap_daemon` | `bootstrap_daemon.h:20` | HTTP client to upstream node; trust-forwarding surface |
| `m_host_fails_score` | `core_rpc_server.h:285` | IP-keyed fail counter used for IP banning; mutex-protected |

## 7. Consensus reachability

`src/rpc/` is **not directly consensus-reachable**. It owns no block or transaction validation logic. All consensus decisions occur inside `cryptonote_core`:
- `on_send_raw_tx` → `m_core.handle_incoming_tx` (core_rpc_server.cpp:1275) — validation happens in `cryptonote_core`
- `on_submitblock` → `m_core.handle_block_found` (core_rpc_server.cpp:2196) — block acceptance decided in `cryptonote_core` / `Blockchain`

Indirect paths exist: a resource-exhaustion attack via RPC that stalls the daemon's main thread or LMDB I/O (e.g., large `get_output_distribution` requests or enormous `get_blocks` batches) could delay or wedge block-acceptance processing on the same node, causing liveness failures (consensus_dos, indirect). This does not cause divergence between nodes — other nodes continue normally — but the targeted node may fall behind or reject incoming blocks during recovery, which is a DoS rather than a chain split.

## 8. Trust boundaries & untrusted inputs

All HTTP and ZMQ connections are externally reachable. Unless `--rpc-login` is configured, no authentication is required for any endpoint. Untrusted bytes enter at:

| Input point | File:line |
|---|---|
| Raw transaction hex (`req.tx_as_hex`) in `on_send_raw_tx` | core_rpc_server.cpp:1254 |
| Block blob hex (`req[0]`) in `on_submitblock` | core_rpc_server.cpp:2168 |
| Block blob hex in `on_calcpow` (`req.block_blob`) | core_rpc_server.cpp:1946 |
| Block template blob in `on_add_aux_pow` (`req.blocktemplate_blob`) | core_rpc_server.cpp:2107 |
| `req.amounts` vector in `on_get_output_distribution` / `on_get_output_distribution_bin` | core_rpc_server.cpp:3298 / 3348 |
| `req.heights` vector in `on_get_blocks_by_height` | core_rpc_server.cpp:757 |
| `req.txs_hashes` in `on_get_transactions` | core_rpc_server.cpp:907 |
| `req.key_images` hex strings in `on_is_key_image_spent` | core_rpc_server.cpp:1154 |
| `req.outputs` list in `on_get_outs_bin` / `on_get_outs` | core_rpc_server.cpp:812 / 840 |
| `req.txid_template` and `req.num_matching_bits` in `on_get_txids_loose` | core_rpc_server.cpp:3435 |
| ZMQ request frame (arbitrary string) parsed by `DaemonHandler::handle` | daemon_handler.h:136 |
| Bootstrap daemon address / proxy string set via `on_set_bootstrap_daemon` | core_rpc_server.cpp:176 |

## 9. Per-bug-class risk

### inflation
**Label:** `{sev: none, like: rare, conf: high}`

non_reachability: The RPC layer only reads supply-related fields (e.g., `get_coinbase_tx_sum` at core_rpc_server.cpp:2941) and never writes to emission state; all supply checks are enforced in `cryptonote_core` and `Blockchain`, which are not bypassed by any RPC path.

### double_spend
**Label:** `{sev: none, like: rare, conf: high}`

non_reachability: Key-image tracking and uniqueness enforcement reside entirely in `Blockchain::check_tx_inputs` (called through `m_core.handle_incoming_tx` at core_rpc_server.cpp:1275); the RPC layer has no write path to the key-image set that bypasses that check.

### chain_split
**Label:** `{sev: none, like: rare, conf: high}`

non_reachability: Block acceptance and chain-selection are decided in `Blockchain::add_new_block` (called via `m_core.handle_block_found` at core_rpc_server.cpp:2196); the RPC layer does not selectively apply or withhold blocks from any subset of peers, so it cannot cause nodes to diverge on chain state.

### consensus_dos
**Label:** `{sev: med, like: poss, conf: med}`

- `attacker_input:` An unauthenticated caller sends repeated requests to `on_get_output_distribution` (core_rpc_server.cpp:3279) with a large `amounts` vector where each entry is non-zero (non-RingCT), bypassing the process-wide cache at rpc_handler.cpp:45 (which only caches `amount == 0`). Each non-zero amount triggers a full DB scan via `m_core.get_output_distribution` (core_rpc_server.cpp:3300).
- `effect:` LMDB read I/O is saturated; the daemon's response latency for legitimate operations (including block validation) increases, potentially causing the node to lag, fail to propagate blocks in time, or be treated as unreachable by peers (core_rpc_server.cpp:3298–3318).
- `enforcing_check:` In restricted mode (`m_restricted`), non-zero amounts are rejected (core_rpc_server.cpp:3287–3292). On unrestricted ports, there is no rate limit or per-IP throttle on this endpoint beyond the global connection count (`arg_rpc_max_connections`, core_rpc_server.h:72). IP banning applies only after repeated RPC failures (`add_host_fail`), which this path does not trigger.
- `boundary_condition:` Exploitable only on the unrestricted RPC port (default). Operators running with `--restricted-rpc` or `--rpc-login` reduce but do not eliminate the surface (login is bypassed if `disable_rpc_ban` is set, rpc_args.h:70).

### theft_keycompromise
**Label:** `{sev: none, like: rare, conf: high}`

non_reachability: The RPC layer never handles private keys; wallet keys are managed in `wallet/`. No RPC handler reads or returns private key material.

### privacy_leak
**Label:** `{sev: med, like: poss, conf: high}`

- `attacker_input:` Any unauthenticated caller sends requests to unrestricted public endpoints. Specifically: (a) `on_get_transaction_pool` (core_rpc_server.cpp:2871 area; listed core_rpc_server.h:120) returns full transaction pool contents including fee, weight, and receive timestamp, from which sender timing and fee behavior can be inferred; (b) `on_is_key_image_spent` (core_rpc_server.cpp:1139) reveals whether a specific key image is in the blockchain or pool; (c) `on_get_txids_loose` (core_rpc_server.cpp:3404) enables k-anonymous TXID lookup — but the `num_matching_bits` parameter controls how coarse the query is, and a high bit count reveals the exact TXID.
- `effect:` Correlating pool membership, key-image spend timing, and TXID lookups can assist output-linkage attacks against ring signatures, narrowing the effective anonymity set. The `on_get_info` handler on the unrestricted port returns version strings, sync state, and database size (core_rpc_server.cpp:423–501), which can fingerprint a node and its operator.
- `enforcing_check:` `on_get_transaction_pool` checks `!restricted` before including sensitive fields (`per_tx_pool_tx_details`, core_rpc_server.cpp:939–940). `on_get_txids_loose` validates that the template is zeroed correctly for the claimed bit count and warns the caller if not (core_rpc_server.cpp:3442–3447). The `on_get_info` handler suppresses several fields in restricted mode (core_rpc_server.cpp:473–499).
- `boundary_condition:` Full privacy-leak surface is present on the unrestricted port at all times. Restricted mode (`m_restricted`) suppresses some fields but does not remove the pool-query or key-image-spent endpoints entirely.

### rpc_wallet_rce_dos
**Label:** `{sev: high, like: likely, conf: high}`

- `attacker_input:` An unauthenticated remote client sends a crafted request to any of the unauthenticated HTTP or ZMQ endpoints. Several high-risk sub-paths exist:
  1. `on_send_raw_tx`: `req.tx_as_hex` (attacker bytes) is hex-decoded (core_rpc_server.cpp:1254–1261), then `cryptonote::tx_sanity_check` is called on the resulting blob (core_rpc_server.cpp:1263), then `m_core.handle_incoming_tx` deserializes and validates the blob through the full cryptonote parser (core_rpc_server.cpp:1275). A malformed blob that passes sanity check but triggers a parsing edge case in the deserialization path would exercise deep parser code with attacker-controlled bytes.
  2. `on_submitblock`: `req[0]` hex blob → `parse_and_validate_block_from_blob` (core_rpc_server.cpp:2179) then `check_incoming_block_size` (core_rpc_server.cpp:2188), then `handle_block_found` — all with attacker data.
  3. `on_get_output_distribution` / `on_get_output_distribution_bin`: Attacker supplies an unbounded `amounts` vector; each element drives a separate DB scan loop (core_rpc_server.cpp:3298); no cap on `amounts.size()` exists on the unrestricted port (only `req.amounts != std::vector<uint64_t>(1, 0)` is blocked in restricted mode at core_rpc_server.cpp:3287).
  4. `on_get_blocks`: `req.block_ids` is a user-supplied vector of hashes consumed in `find_blockchain_supplement` (core_rpc_server.cpp:599); `req.max_block_count` is capped at `COMMAND_RPC_GET_BLOCKS_FAST_MAX_BLOCK_COUNT` but no restriction exists on `block_ids` list size on the unrestricted port.
  5. `on_calcpow`: `req.block_blob` is parsed and hashed using the RandomX/Cryptonight path (core_rpc_server.cpp:1988); only gated by `!m_restricted` (core_rpc_server.h:145).
- `effect:` At minimum, any of the above can cause the daemon process to consume large amounts of CPU and memory (DoS). At worst, a memory-safety bug in the deep parser paths (`parse_and_validate_block_from_blob`, `parse_and_validate_tx_from_blob`, varint decode in `decompress_integer_array` at core_rpc_server_commands_defs.h:58–72) could yield remote code execution. The `on_update download` path (core_rpc_server.cpp:3140) on the unrestricted port executes a file download from a URL derived partly from version strings returned by an external server, which is a different RCE-adjacent surface if the update-check response is tampered with.
- `enforcing_check:` `tx_sanity_check` at core_rpc_server.cpp:1263 is a lightweight pre-filter. `check_incoming_block_size` at core_rpc_server.cpp:2188 limits block blob size. `MAX_RESTRICTED_GLOBAL_FAKE_OUTS_COUNT = 5000` limits output requests in restricted mode (core_rpc_server.cpp:812). `RESTRICTED_TRANSACTIONS_COUNT = 100` limits transaction-batch size in restricted mode (core_rpc_server.cpp:901). Connection count limits (`arg_rpc_max_connections`, `arg_rpc_max_connections_per_public_ip`) provide partial DoS mitigation (core_rpc_server.h:70–72; core_rpc_server.cpp:342–350). IP banning via `add_host_fail` activates only after multiple rejected requests (core_rpc_server.cpp:388–403).
- `boundary_condition:` Full attack surface is present on any unrestricted RPC port. Restricted mode reduces but does not eliminate the surface. `--rpc-login` gates HTTP access but requires client configuration; ZMQ has a separate restricted list (`zmq_restricted_methods.h:40`). `on_calcpow` is always unrestricted-only (core_rpc_server.h:145). `on_pop_blocks` (core_rpc_server.cpp:3173) has no auth guard visible in the URI map beyond `!m_restricted` — it calls `pop_blocks(req.nblocks)` directly with attacker-supplied count, which can reorganize the local blockchain state without bound.

## 10. Open questions / unverified

1. **`decompress_integer_array` safety**: The varint decode loop in `core_rpc_server_commands_defs.h:58–72` reads an attacker-supplied `std::string` byte-by-byte; the loop exit condition `read > 0 && read <= 256` was noted but the behavior when `read_varint` returns error values was not traced fully into the epee implementation. Whether a malformed varint sequence can cause an out-of-bounds read or integer overflow in the loop deserves deeper inspection.

2. **`on_pop_blocks` auth boundary**: `on_pop_blocks` is gated only by `!m_restricted` (core_rpc_server.h:136) and calls `m_core.get_blockchain_storage().pop_blocks(req.nblocks)` (core_rpc_server.cpp:3177) with no upper bound on `req.nblocks`. Whether `pop_blocks` itself enforces a safe minimum-height floor was not verified in this pass.

3. **Bootstrap daemon SSRF**: When `--bootstrap-daemon-address auto` is used, `bootstrap_daemon` fetches a node list from the local node's own `get_public_nodes` endpoint, then forwards all subsequent RPC responses from the chosen remote node unverified (bootstrap_daemon.h:36–73). Whether the caller can influence bootstrap target selection to receive crafted responses was not fully traced.

4. **ZMQ `DaemonHandler::handle` deserialization**: The ZMQ handler parses incoming `std::string` frames as JSON/binary without the same connection-count limits as the HTTP server; the epee-absence means the ZMQ request parsing layer is entirely in `daemon_handler.cpp` — the deserialization depth was not traced in this pass.

5. **`on_get_txids_loose` big-endian guard**: The entire endpoint returns an error on big-endian systems (core_rpc_server.cpp:3472–3476) citing implementation details of `BlockchainLMDB::compare_hash32`; this conditional compile suggests the TXID template zeroing check on little-endian may have subtly different semantics worth reviewing against the DB key ordering.

6. **`on_update` download path**: The download URI is constructed from version strings returned by `tools::check_updates` (core_rpc_server.cpp:3097); if the remote update-check endpoint is compromised or the response is tampered with in transit, the daemon downloads and stores a file at an operator-controlled path. Whether the file is ever executed was not traced.

## 11. Provenance

- **Model**: Claude Sonnet 4.6 (claude-sonnet-4-6)
- **Passes**: Single pass; source files read listed below
- **Files read** (all from `$STAGING/monero/src/rpc/` unless noted):
  - `core_rpc_server.h` (full)
  - `core_rpc_server.cpp` (full, 3548 lines, read in segments)
  - `core_rpc_server_commands_defs.h` (first 100 lines — struct definitions and varint helpers)
  - `rpc_handler.h` (full)
  - `rpc_handler.cpp` (full)
  - `rpc_args.h` (full)
  - `daemon_handler.h` (full)
  - `zmq_server.h` (full)
  - `zmq_pub.h` (full)
  - `zmq_restricted_methods.h` (full)
  - `bootstrap_daemon.h` (full)
  - `CMakeLists.txt` (full)
  - `$STAGING/inputs/page-template.md`
  - `$STAGING/inputs/risk-taxonomy.md`
  - `$STAGING/inputs/deny-read.md`
  - `$STAGING/inputs/DISCLOSURE-excerpt.md`
- **Attestation**: This page was authored from source code and in-tree comments only, at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`. The author did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers).
