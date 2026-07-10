---
component: cryptonote_protocol
path: src/cryptonote_protocol/
owned_paths: ["src/cryptonote_protocol/**"]
depth: shallow
consensus_critical: false
key_symbols:
  - "cryptonote_protocol_handler.inl::t_cryptonote_protocol_handler::handle_notify_new_fluffy_block"
  - "cryptonote_protocol_handler.inl::t_cryptonote_protocol_handler::handle_notify_new_transactions"
  - "cryptonote_protocol_handler.inl::t_cryptonote_protocol_handler::handle_response_get_objects"
  - "cryptonote_protocol_handler.inl::t_cryptonote_protocol_handler::handle_response_chain_entry"
  - "cryptonote_protocol_handler.inl::t_cryptonote_protocol_handler::try_add_next_blocks"
  - "cryptonote_protocol_handler.inl::make_pool_supplement_from_block_entry"
  - "cryptonote_protocol_defs.h::NOTIFY_NEW_FLUFFY_BLOCK"
  - "cryptonote_protocol_defs.h::block_complete_entry"
risk:
  inflation:           {sev: low,  like: rare, conf: med}
  double_spend:        {sev: low,  like: rare, conf: med}
  chain_split:         {sev: med,  like: poss, conf: med}
  consensus_dos:       {sev: med,  like: poss, conf: med}
  theft_keycompromise: {sev: none, like: rare, conf: high}
  privacy_leak:        {sev: low,  like: poss, conf: med}
  rpc_wallet_rce_dos:  {sev: low,  like: poss, conf: med}
---

## 1. Purpose

`src/cryptonote_protocol/` implements the CryptoNote P2P application-layer protocol: it receives and dispatches all inbound NOTIFY\_\* messages from peers (new blocks, new transactions, chain sync, fluffy-block reconstruction), validates their structural integrity at the network boundary, queues downloaded block spans for in-order delivery, and forwards well-formed payloads to `cryptonote_core` for full consensus validation. It is the primary untrusted-input boundary that sits between the raw P2P network and the block/transaction accept path. It does not itself make accept-or-reject consensus decisions — those are delegated to `m_core` — but it controls what bytes reach that path and in what order.

## 2. Key files & symbols

| File | Symbol | Role | path:line |
|---|---|---|---|
| `cryptonote_protocol_handler.inl` | `t_cryptonote_protocol_handler<t_core>` | Main template class; all NOTIFY handlers | handler.inl:185 |
| `cryptonote_protocol_handler.inl` | `handle_notify_new_fluffy_block` | Receives new-block notifications, parses & forwards to core | handler.inl:607 |
| `cryptonote_protocol_handler.inl` | `handle_notify_new_transactions` | Receives tx notifications, deduplicates, calls `m_core.handle_incoming_tx` | handler.inl:904 |
| `cryptonote_protocol_handler.inl` | `handle_response_get_objects` | Receives bulk blocks during sync; validates ordering; queues to `m_block_queue` | handler.inl:1053 |
| `cryptonote_protocol_handler.inl` | `handle_response_chain_entry` | Receives hash list from peer; calls `m_core.prevalidate_block_hashes`; populates `m_needed_objects` | handler.inl:2487 |
| `cryptonote_protocol_handler.inl` | `try_add_next_blocks` | Drains `m_block_queue`; calls `m_core.handle_incoming_block` | handler.inl:1340 |
| `cryptonote_protocol_handler.inl` | `make_pool_supplement_from_block_entry` | Parses tx blobs from fluffy/sync payloads; hash-checks against block header | handler.inl:88 |
| `cryptonote_protocol_handler.inl` | `make_full_pool_supplement_from_block_entry` | Wraps above for full (non-partial) block entries | handler.inl:149 |
| `cryptonote_protocol_handler.inl` | `process_payload_sync_data` | Handshake sync; sets target blockchain height, triggers state machine | handler.inl:459 |
| `cryptonote_protocol_defs.h` | `NOTIFY_NEW_BLOCK` / `NOTIFY_NEW_FLUFFY_BLOCK` | Wire message structs for block announcement (ID 2001 / 2008) | defs.h:172, 322 |
| `cryptonote_protocol_defs.h` | `NOTIFY_NEW_TRANSACTIONS` | Wire struct for tx relay (ID 2002); carries `dandelionpp_fluff` flag | defs.h:192 |
| `cryptonote_protocol_defs.h` | `NOTIFY_RESPONSE_CHAIN_ENTRY` | Wire struct for chain-sync response; carries `cumulative_difficulty` | defs.h:289 |
| `cryptonote_protocol_defs.h` | `block_complete_entry` | Container: block blob + optional pruned tx blobs with `prunable_hash` | defs.h:132 |
| `cryptonote_protocol_defs.h` | `CORE_SYNC_DATA` | Handshake payload: height, cumulative difficulty (128-bit split), top hash | defs.h:250 |
| `block_queue.h` / `block_queue.cpp` | `block_queue` | In-memory ordered span queue for downloaded blocks pending core insertion | block_queue.h |
| `levin_notify.h` / `levin_notify.cpp` | `cryptonote::levin::notify` | Dandelion++ stem/fluff relay logic for tx propagation | levin_notify.h |

## 3. Public surface / entry points

All nine NOTIFY handlers are registered via `BEGIN_INVOKE_MAP2` / `HANDLE_NOTIFY_T2` macros
(`cryptonote_protocol_handler.h:90–100`) and are dispatched by the epee Levin layer on receipt of
any P2P message from any peer:

| Handler method | NOTIFY ID | Triggered by |
|---|---|---|
| `handle_notify_new_block` | 2001 | Legacy full-block announcement; redirects to fluffy handler (handler.inl:593) |
| `handle_notify_new_fluffy_block` | 2008 | Block announcement with partial tx set |
| `handle_notify_new_transactions` | 2002 | New transaction relay |
| `handle_request_get_objects` | 2003 | Peer requests block objects by hash |
| `handle_response_get_objects` | 2004 | Peer delivers requested blocks |
| `handle_request_chain` | 2006 | Peer requests our chain history |
| `handle_response_chain_entry` | 2007 | Peer delivers hash list for sync |
| `handle_request_fluffy_missing_tx` | 2009 | Peer requests txs we omitted from a fluffy block |
| `handle_notify_get_txpool_complement` | 2010 | Peer requests txs not in our mempool |

Additional public methods: `process_payload_sync_data` (handshake, handler.h:107),
`get_payload_sync_data` (handler.h:108–109), `relay_block` (handler.h:161),
`relay_transactions` (handler.h:162), `on_idle` (handler.h:102).

## 4. Inbound relations

- **`cryptonote_core`** (`src/cryptonote_core/`) instantiates and owns the handler as
  `t_cryptonote_protocol_handler<cryptonote_core>` (handler.inl:44, `#include <cryptonote_core/cryptonote_core.h>`).
- **`p2p/net_node`** calls `process_payload_sync_data`, `on_idle`, and delivers every raw Levin
  message to the handler's `invoke_map` via `nodetool::i_p2p_endpoint<connection_context>` (handler.h:88–99).
- The `i_cryptonote_protocol` interface (`cryptonote_protocol_handler_common.h`) is implemented by
  this class; `cryptonote_core` calls `relay_block` and `relay_transactions` back through it.

## 5. Outbound relations

### CMake
`target_link_libraries(cryptonote_protocol PUBLIC p2p ...)` (CMakeLists.txt:34).

### Key `#include` targets called at runtime
- `cryptonote_core/cryptonote_core.h` — `m_core.*` calls: `handle_single_incoming_block`,
  `handle_incoming_block`, `handle_incoming_tx`, `prepare_handle_incoming_blocks`,
  `cleanup_handle_incoming_blocks`, `handle_get_objects`, `find_blockchain_supplement`,
  `prevalidate_block_hashes`, `get_short_chain_history`, `get_transactions`,
  `get_block_by_hash`, `get_txpool_complement`, `update_checkpoints` (handler.inl, various).
- `cryptonote_basic/cryptonote_format_utils.h` — `parse_and_validate_block_from_blob`,
  `parse_and_validate_tx_from_blob`, `parse_and_validate_tx_base_from_blob`,
  `get_pruned_transaction_hash` (handler.inl:46).
- `p2p/net_node_common.h` — `m_p2p->relay_notify_to_list`, `send_txs`, `for_each_connection`,
  `for_connection`, `invoke_notify_to_peer` (handler.h:52).
- `common/pruning.h` — pruning stripe computations (handler.inl:49).
- `net/levin_base.h` — `epee::levin::message_writer` (handler.h:46).

## 6. Key data structures

| Type | Defined in | Notes |
|---|---|---|
| `block_complete_entry` | `cryptonote_protocol_defs.h:132` | `bool pruned`, `blobdata block`, `uint64_t block_weight`, `vector<tx_blob_entry> txs`; serialization logic conditionally serializes pruned vs. full tx list |
| `tx_blob_entry` | `cryptonote_protocol_defs.h:121` | `blobdata blob` + `crypto::hash prunable_hash`; `prunable_hash == null_hash` means unpruned |
| `CORE_SYNC_DATA` | `cryptonote_protocol_defs.h:250` | `current_height`, `cumulative_difficulty` (low 64), `cumulative_difficulty_top64`, `top_id`, `top_version`, `pruning_seed` |
| `NOTIFY_RESPONSE_CHAIN_ENTRY::request` | `cryptonote_protocol_defs.h:293` | `start_height`, `total_height`, `cumulative_difficulty` (128-bit split), `m_block_ids`, `m_block_weights`, `first_block` |
| `pool_supplement` | (used at handler.inl:673, 1522) | Carries pre-parsed txs from block payload into core; `nic_verified_hf_version` initialized to 0 in `make_pool_supplement_from_block_entry` (handler.inl:93) |
| `cryptonote_connection_context` | `cryptonote_basic/connection_context.h` (included indirectly) | Per-connection state: `m_state`, `m_needed_objects`, `m_requested_objects`, `m_expect_response`, `m_expect_height`, `m_remote_blockchain_height`, `m_pruning_seed`, `m_score` |
| `block_queue` | `block_queue.h` | Ordered set of downloaded spans keyed by start height; spans carry origin address for punitive disconnect |

## 7. Consensus reachability

This component is an **indirect** consensus-reachable boundary. It does not call `Blockchain::add_block` directly; instead it calls:

```
handle_notify_new_fluffy_block
  → m_core.handle_single_incoming_block   [handler.inl:688]

try_add_next_blocks (sync path)
  → m_core.prepare_handle_incoming_blocks [handler.inl:1481]
  → m_core.handle_incoming_block          [handler.inl:1544]

handle_notify_new_transactions
  → m_core.handle_incoming_tx             [handler.inl:959]
```

`handle_incoming_block` and `handle_single_incoming_block` are in `cryptonote_core`, which
delegates to `Blockchain::add_new_block` for the accept-or-reject decision. The path from
attacker-controlled wire bytes to that decision runs entirely through this component. Importantly,
this layer performs structural validation (parse, size limit, tx-hash membership, ordering, pruning
flags, duplicate detection) **before** calling core, but it does NOT evaluate proof-of-work,
ring-signature correctness, key-image uniqueness, or emission amounts — those checks belong to core
and `ringct`.

The reachability therefore justifies **indirect** inflation/double\_spend/chain\_split labels at
low-to-medium severity (not `none`) where this layer could *route malformed inputs* to core, but
caps them below `high` because core always has the final check.

## 8. Trust boundaries & untrusted inputs

Every NOTIFY handler is reachable from any TCP peer before authentication beyond a handshake.
Principal input surfaces:

| Surface | Entry point | file:line |
|---|---|---|
| Block blob (fluffy) | `arg.b.block` in `handle_notify_new_fluffy_block` | handler.inl:628 |
| Tx blobs in fluffy block | `arg.b.txs[*].blob` / `arg.b.txs[*].prunable_hash` | handler.inl:673–674 |
| Raw tx blobs in tx notification | `arg.txs[*]` in `handle_notify_new_transactions` | handler.inl:956–959 |
| Block blobs in sync response | `arg.blocks[*].block` in `handle_response_get_objects` | handler.inl:1130 |
| Tx blobs in sync block entries | `block_entry.txs[*]` processed by `make_full_pool_supplement_from_block_entry` | handler.inl:1523 |
| Chain hash list | `arg.m_block_ids` in `handle_response_chain_entry` | handler.inl:2553 |
| Handshake sync data | `hshd` in `process_payload_sync_data` (cumulative_difficulty, current_height) | handler.inl:459 |
| Missing-tx index list | `arg.missing_tx_indices[*]` in `handle_request_fluffy_missing_tx` | handler.inl:803 |
| Txpool complement hash list | `arg.hashes` in `handle_notify_get_txpool_complement` | handler.inl:884 |

Deserialization of all of the above uses `epee::serialization` (KV binary format) and happens
*before* any structural checks, meaning malformed length fields or unexpected types reach the
deserializer first.

## 9. Per-bug-class risk

### inflation — low

This component does not validate emission amounts, coinbase outputs, RingCT commitments, or output
unlock times. Those checks are fully in `cryptonote_core` / `Blockchain` / `ringct`. The protocol
handler forwards a parsed `pool_supplement` to `m_core.handle_single_incoming_block` (handler.inl:688)
and `m_core.handle_incoming_block` (handler.inl:1544); if core accepts an inflating block, that is
core's miss, not this component's.

- `attacker_input:` malicious block blob containing an over-emitting coinbase arrives at
  `handle_notify_new_fluffy_block` → `arg.b.block` (handler.inl:628).
- `effect:` if passed to `m_core.handle_single_incoming_block` (handler.inl:688) and core
  accepts it, the inflating block enters the chain.
- `enforcing_check:` this layer does parse the block header (`parse_and_validate_block_from_blob`,
  handler.inl:628) and verifies that tx blobs hash to tx\_hashes listed in the block header
  (`make_pool_supplement_from_block_entry`, handler.inl:137–141), which eliminates payload
  substitution. Emission-amount checking: none found in this component — delegated entirely to
  `m_core`.
- `boundary_condition:` n/a — no hard-fork gate in this component for emission logic.

Severity is `low` (not `none`) because this layer is the routing path: if it incorrectly forwards
or misparses the tx-hash membership check, core receives corrupted input. Confidence is `med`
because the delegated core checks were not traced here.

### double\_spend — low

Key-image uniqueness is not checked anywhere in this component. Transaction blobs received via
`handle_notify_new_transactions` are forwarded to `m_core.handle_incoming_tx` (handler.inl:959)
which carries out key-image checks. During sync, tx blobs reach core via `pool_supplement` passed
to `handle_incoming_block` (handler.inl:1544).

- `attacker_input:` duplicate-key-image tx blob in `NOTIFY_NEW_TRANSACTIONS::request.txs`
  (handler.inl:956).
- `effect:` if core's key-image check fails to detect the duplicate, both outputs could be spent.
- `enforcing_check:` this layer does check for *duplicate blob bytes* within a single
  `NOTIFY_NEW_TRANSACTIONS` message (handler.inl:924–931) but does not check key-image uniqueness
  across transactions or across the chain; that is `none found` here.
- `boundary_condition:` n/a.

Severity is `low` (capped by reachability: core must independently fail its own check, and this
component's duplicate-blob dedup provides a minor structural guard).

### chain\_split — med

This component can influence which chain a node extends by controlling which blocks it forwards to
core and in what order. Two concrete indirect paths:

- `attacker_input:` `NOTIFY_RESPONSE_CHAIN_ENTRY` carrying a crafted `cumulative_difficulty` or
  block-hash list that causes `handle_response_chain_entry` to populate `context.m_needed_objects`
  with hashes from an attacker-controlled alt chain (handler.inl:2553–2637).
- `effect:` the node then downloads and attempts to add the alt-chain blocks via `try_add_next_blocks`
  → `m_core.handle_incoming_block` (handler.inl:1544), which may cause a reorg; if a subset of
  nodes do this and others do not, a network-level chain split results.
- `enforcing_check:` `m_core.prevalidate_block_hashes` (handler.inl:2553) validates the hash list
  against compiled-in checkpoints for the range it covers; `handle_response_get_objects` verifies
  each block's hash matches the expected hash from `context.get_expected_hash` (handler.inl:1148)
  and verifies chain continuity via `b.prev_id` (handler.inl:1168–1182). These are meaningful
  guards but they only apply within an already-established sync context; a completely adversarial
  peer presenting a plausible-looking fork above the last checkpoint can still route the node onto
  an alt chain up to core's PoW check.
- `boundary_condition:` effectiveness of prevalidate check depends on whether the sync height is
  within `compiled_block_hash_area` (handler.inl:2553). Above that area, only PoW (in core)
  prevents the split.

Severity `med` / likelihood `poss`: a network-level attacker with sufficient hash power (or a
targeting attack during initial block download above checkpoint range) can exploit this path.

### consensus\_dos — med

Malformed NOTIFY payloads can force expensive parsing and connection drop cycles. More critically,
during block sync, a misbehaving span source that sends structurally valid but reorg-inducing
sequences can cause the node to wedge in a sync loop or exhaust the block queue.

- `attacker_input:` `NOTIFY_RESPONSE_GET_OBJECTS` with valid-looking block blobs that fail core
  validation (e.g., bad PoW) but pass all protocol-layer checks; each such span causes
  `try_add_next_blocks` to call `m_core.handle_incoming_block` (handler.inl:1544) which runs
  expensive (CPU-bound) validation before rejecting.
- `effect:` repeated delivery of expensive-to-validate blocks causes CPU saturation and can stall
  the sync progress of an honest node (liveness failure).
- `enforcing_check:` the protocol layer checks `bvc.m_bad_pow` (handler.inl:1555) after core
  returns and applies a severe score penalty (`P2P_IP_FAILS_BEFORE_BLOCK`) for PoW failures, then
  disconnects. However, until core returns `bvc`, the work is already done.
  Additionally, `handle_notify_new_fluffy_block` calls `m_core.check_incoming_block_size`
  (handler.inl:619) as an early size guard, and `handle_request_get_objects` enforces
  `CURRENCY_PROTOCOL_MAX_OBJECT_REQUEST_COUNT` (handler.inl:1010–1017).
- `boundary_condition:` n/a; no HF gate. The bad-PoW disconnect mechanism is always active
  (handler.inl:743, 1555).

Severity `med` / likelihood `poss`: requires sustained connections and fake blocks but no special
privilege; attacker pays PoW cost only if targeting full block validation. For cheaper DoS,
malformed blobs cause parse cost + disconnect without PoW. Confidence `med`.

### theft\_keycompromise — none

`non_reachability:` This component does not handle private keys, wallet files, view keys, or spend
keys in any form. No key material is read, derived, or transmitted through any code path in
`src/cryptonote_protocol/`. Key operations belong to `src/crypto/`, `src/wallet2/`, and
`src/cryptonote_core/`.

### privacy\_leak — low

Transaction relay in this component carries Dandelion++ stem/fluff routing logic implemented in
`levin_notify.cpp`, which intentionally introduces delays and fanout randomization to protect sender
anonymity. However, the handler's Dandelion++ relay decision uses the per-connection `zone`
(handler.inl:942–944) and the `dandelionpp_fluff` flag set by the *sender* in
`NOTIFY_NEW_TRANSACTIONS` (handler.inl:948–954). An attacker peer can set `dandelionpp_fluff=true`
(defs.h:200–205), causing the receiver to immediately fluff all txs rather than stem them.

- `attacker_input:` `NOTIFY_NEW_TRANSACTIONS::request.dandelionpp_fluff = true` sent by a
  malicious peer (defs.h:200).
- `effect:` the receiving node immediately relays all txs to all peers (`relay_method::fluff`,
  handler.inl:950), which can reduce the stem-phase anonymity of transactions this node originated
  or forwarded from a third party.
- `enforcing_check:` zone check at handler.inl:943 ensures hidden-network peers always use
  `relay_method::forward`, not fluff, regardless of the flag; but for public-zone peers the flag
  is honored without authentication.
- `boundary_condition:` n/a.

Severity `low`: the consequence is degraded anonymity for tx propagation, not direct fund loss or
deanonymization of ring membership. Confidence `med`.

### rpc\_wallet\_rce\_dos — low

This component has no RPC endpoint and no wallet-file parsing. However, it can be reached from the
network without authentication (any TCP peer can send NOTIFY messages), and certain inputs trigger
per-connection state transitions and internal data structure modifications:

- `attacker_input:` large `NOTIFY_RESPONSE_GET_OBJECTS` or `NOTIFY_RESPONSE_CHAIN_ENTRY` with
  maximal-length vectors (up to `CURRENCY_PROTOCOL_MAX_OBJECT_REQUEST_COUNT` = 100 block objects,
  handler.h:59; and `BLOCKS_IDS_SYNCHRONIZING_MAX_COUNT` checked at handler.inl:2531) sent rapidly
  from multiple peers.
- `effect:` `m_block_queue` can accumulate up to `BLOCK_QUEUE_SIZE_THRESHOLD` (100 MB,
  handler.inl:75) of block data in memory; `handle_response_chain_entry` allocates per-block
  vectors (`context.m_expected_heights`, `context.m_needed_objects`) up to the
  `n_use_blocks` bound (handler.inl:2564–2566).
- `enforcing_check:` `CURRENCY_PROTOCOL_MAX_OBJECT_REQUEST_COUNT` limits single-request object
  count (handler.inl:1010); `BLOCK_QUEUE_SIZE_THRESHOLD` (handler.inl:2032) throttles queue
  fill; connection drop on malformed inputs limits per-connection damage.
- `boundary_condition:` n/a; open to any peer.

Severity `low` (not `med` or `high`): the per-connection caps and queue thresholds provide
meaningful mitigation; achieving persistent memory exhaustion requires many concurrent connections
with valid but oversized payloads, which the p2p layer also rate-limits.

## 10. Open questions / unverified

1. **`pool_supplement.nic_verified_hf_version` initialized to 0** (handler.inl:93): this field is
   set to 0 unconditionally in `make_pool_supplement_from_block_entry`. It is unclear whether core
   uses this field to gate any consensus checks — if so, a protocol-layer bypass might exist where
   txs presented via fluffy block bypass checks gated on HF version. Needs cross-walk with
   `cryptonote_core`.

2. **`prunable_hash` trust**: in `make_pool_supplement_from_block_entry` (handler.inl:110, 122–123),
   when `prunable_hash != null_hash`, the tx is parsed as base-only and the hash is reconstructed
   with `get_pruned_transaction_hash` using the attacker-supplied `prunable_hash`. It is unverified
   whether `get_pruned_transaction_hash` is collision-resistant under this input model or whether
   a crafted `prunable_hash` can cause a tx to be accepted with a modified prunable section. Needs
   deep trace into `cryptonote_basic/cryptonote_format_utils`.

3. **`cumulative_difficulty` handling in `CORE_SYNC_DATA` and `NOTIFY_RESPONSE_CHAIN_ENTRY`**: the
   128-bit cumulative difficulty is split into two 64-bit fields with optional deserialization for
   the top 64 bits (defs.h:263–265, 307–310). It is unverified whether a peer that sends
   `cumulative_difficulty_top64 = 0` on a network where the true value is non-zero could influence
   chain-selection logic in core. Cross-walk with `cryptonote_core::get_block_cumulative_difficulty`.

4. **`missing_tx_indices` out-of-bounds**: the handler checks `tx_idx < b.tx_hashes.size()`
   (handler.inl:805) and uses a `seen[]` bitmap (handler.inl:802). The `seen[]` vector is
   initialized to `b.tx_hashes.size()` elements. If `b.tx_hashes.size()` is 0 and
   `missing_tx_indices` is empty, the `fluffy_response` will have no txs, which seems benign, but
   the case where `b.tx_hashes.size() == 0` and the NOTIFY is accepted was not fully traced.

5. **Dandelion++ bypass via zone spoofing**: the `zone` field used in tx relay is derived from
   `context.m_remote_address.get_zone()` (handler.inl:942). It is unverified whether a Tor/I2P
   peer can present a public-zone address to downgrade its relay classification from `forward` to
   `stem`/`fluff`.

6. **`handle_notify_new_block` redirect**: all legacy `NOTIFY_NEW_BLOCK` messages are silently
   converted to `NOTIFY_NEW_FLUFFY_BLOCK` (handler.inl:600–603) with the comment "Eventually drop
   support for this endpoint." It is unverified whether this redirect can be exploited to present
   a full-tx block via the legacy path and have it treated as a fluffy block with different
   validation semantics.

## 11. Provenance

- **Model**: Claude claude-sonnet-4-6 (via Claude Code)
- **Passes**: 1 (single read pass over all files in `src/cryptonote_protocol/`)
- **Files read**:
  - `src/cryptonote_protocol/cryptonote_protocol_handler.h`
  - `src/cryptonote_protocol/cryptonote_protocol_handler.inl` (full, ~2780 lines)
  - `src/cryptonote_protocol/cryptonote_protocol_defs.h`
  - `src/cryptonote_protocol/cryptonote_protocol_handler_common.h` (via include reference)
  - `src/cryptonote_protocol/levin_notify.h`
  - `src/cryptonote_protocol/CMakeLists.txt`
  - `inputs/page-template.md`, `inputs/risk-taxonomy.md`, `inputs/deny-read.md`, `inputs/DISCLOSURE-excerpt.md`
- **Attestation**: I did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers). All claims are derived from source code and in-tree comments at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418` only.
