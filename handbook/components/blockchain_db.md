---
component: blockchain_db
path: src/blockchain_db/
owned_paths: ["src/blockchain_db/**","src/lmdb/**"]
depth: deep
consensus_critical: true
key_symbols:
  - "blockchain_db.cpp::BlockchainDB::add_block"
  - "blockchain_db.cpp::BlockchainDB::add_transaction"
  - "blockchain_db.cpp::BlockchainDB::pop_block"
  - "blockchain_db.cpp::BlockchainDB::fixup"
  - "lmdb/db_lmdb.cpp::BlockchainLMDB::add_block"
  - "lmdb/db_lmdb.cpp::BlockchainLMDB::add_transaction_data"
  - "lmdb/db_lmdb.cpp::BlockchainLMDB::add_output"
  - "lmdb/db_lmdb.cpp::BlockchainLMDB::add_spent_key"
  - "lmdb/db_lmdb.cpp::BlockchainLMDB::has_key_image"
  - "lmdb/db_lmdb.cpp::BlockchainLMDB::get_output_key"
  - "lmdb/db_lmdb.cpp::BlockchainLMDB::open"
  - "lmdb/db_lmdb.cpp::BlockchainLMDB::get_txids_loose"
risk:
  inflation:           {sev: low,  like: rare,   conf: med}
  double_spend:        {sev: med,  like: rare,   conf: med}
  chain_split:         {sev: low,  like: rare,   conf: low}
  consensus_dos:       {sev: med,  like: poss,   conf: med}
  theft_keycompromise: {sev: none, like: rare,   conf: high}
  privacy_leak:        {sev: low,  like: poss,   conf: low}
  rpc_wallet_rce_dos:  {sev: med,  like: poss,   conf: med}
---

# blockchain_db

> Coverage MAP derived from source only at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`. Not a proof of correctness. Paths are relative to `src/blockchain_db/` unless prefixed; `src/lmdb/` entries are the **separate** top-level utility library and are noted explicitly. Inner backend lives at `src/blockchain_db/lmdb/`.

## 1. Purpose

This component is the chain-persistence layer: the abstract `BlockchainDB` store interface (`blockchain_db.h`, `blockchain_db.cpp`) plus its sole concrete backend, `BlockchainLMDB` (`lmdb/db_lmdb.cpp`), which stores blocks, transactions, outputs, output-amount indices, spent key images, the txpool, alt-blocks and hard-fork version mappings in LMDB sub-databases (`blockchain_db.h:44-98` file-level doc). It is "a store for the canonical block chain" that also duplicates spent key images "so it is quick to verify an output hasn't already been spent" and outputs for mixin gathering (`blockchain_db.h:47-63`). The base class factors block addition (key-image extraction, output insertion, amount-output indexing) into `add_block`/`add_transaction` and delegates the actual stores to subclass virtuals (`blockchain_db.cpp:182-307`). The **merged** top-level `src/lmdb/` directory is an *independent* generic LMDB C++ RAII wrapper library (`lmdb_lib`), not the blockchain backend (`src/lmdb/database.h:64-141`).

## 2. Key files & symbols

| file | symbol | role | path:line |
|---|---|---|---|
| blockchain_db.h | `class BlockchainDB` | abstract store contract (pure virtuals + concrete helpers) | `blockchain_db.h:384-1875` |
| blockchain_db.h | `struct output_data_t` | output metadata stored/returned (pubkey, unlock_time, height, commitment) | `blockchain_db.h:124-130` |
| blockchain_db.h | `struct txpool_tx_meta_t` | 192-byte packed txpool metadata incl. relay flags | `blockchain_db.h:154-194` |
| blockchain_db.cpp | `BlockchainDB::add_block` (public) | orchestrates miner+tx insertion, calls subclass `add_block`, advances hardfork | `blockchain_db.cpp:250-307` |
| blockchain_db.cpp | `BlockchainDB::add_transaction` | extracts key images → `add_spent_key`; inserts outputs; rejects unknown input types | `blockchain_db.cpp:182-248` |
| blockchain_db.cpp | `BlockchainDB::pop_block` | reverses top block: `remove_block` then per-tx `remove_transaction` | `blockchain_db.cpp:314-329` |
| blockchain_db.cpp | `BlockchainDB::remove_transaction` | extracts key images → `remove_spent_key`; removes tx data | `blockchain_db.cpp:336-350` |
| blockchain_db.cpp | `BlockchainDB::fixup` | one-shot re-sync trigger for the historic missing-key-image bug | `blockchain_db.cpp:453-489` |
| blockchain_db.cpp | `new_db()` | factory → `new BlockchainLMDB()` | `blockchain_db.cpp:164-167` |
| lmdb/db_lmdb.cpp | `BlockchainLMDB::add_block` | stores block blob/info, dup-block & parent checks | `lmdb/db_lmdb.cpp:775-851` |
| lmdb/db_lmdb.cpp | `BlockchainLMDB::add_transaction_data` | stores tx blob/index, dup-tx check | `lmdb/db_lmdb.cpp:894-974` |
| lmdb/db_lmdb.cpp | `BlockchainLMDB::add_output` | stores output, computes amount-output index | `lmdb/db_lmdb.cpp:1054-1119` |
| lmdb/db_lmdb.cpp | `BlockchainLMDB::add_spent_key` | DB-layer double-spend guard (`MDB_NODUPDATA`) | `lmdb/db_lmdb.cpp:1259-1274` |
| lmdb/db_lmdb.cpp | `BlockchainLMDB::has_key_image` | spent-key lookup used by validation | `lmdb/db_lmdb.cpp:3548-3563` |
| lmdb/db_lmdb.cpp | `BlockchainLMDB::get_output_key` | returns output_data_t for ring members | `lmdb/db_lmdb.cpp:3435-3467` |
| lmdb/db_lmdb.cpp | `BlockchainLMDB::open` | env/mapsize/version-check/migrate | `lmdb/db_lmdb.cpp:1377-1628` |
| lmdb/db_lmdb.cpp | `BlockchainLMDB::get_txids_loose` | nbits txid-template match (RPC) | `lmdb/db_lmdb.cpp:3144-3194` |
| lmdb/db_lmdb.cpp | `mdb_txn_safe` | RAII txn + concurrency gate | `lmdb/db_lmdb.cpp:358-470`, `lmdb/db_lmdb.h:128-167` |
| lmdb/db_lmdb.cpp | `migrate` | schema migration dispatcher (v0→v5) | `lmdb/db_lmdb.cpp:5755-5767` |
| testdb.h | `class BaseTestDB` | stub `BlockchainDB` for tests (non-shipping) | `testdb.h` (whole file) |
| locked_txn.h | `class LockedTXN` | batch RAII used by txpool callers | `locked_txn.h:41-54` |
| **src/lmdb/** database.h | `class lmdb::database` | generic LMDB env wrapper (separate lib, not backend) | `src/lmdb/database.h:64-141` |
| **src/lmdb/** transaction.h | `read_txn`/`write_txn`/`suspended_txn` | typed txn handles for `lmdb_lib` | `src/lmdb/transaction.h:91-96` |

## 3. Public surface / entry points

- **Factory:** `cryptonote::new_db()` (`blockchain_db.cpp:164-167`) and `BlockchainDB::init_options()` (`blockchain_db.cpp:169-173`) registering `--db-sync-mode` / `--db-salvage` (`blockchain_db.cpp:153-162`).
- **Abstract contract:** the entire pure-virtual surface of `BlockchainDB` (`blockchain_db.h:384-1875`) — block/tx/output reads, `add_block`, `pop_block`, `has_key_image(s)`, output-key/index getters, txpool ops, pruning, alt-blocks, hard-fork storage, histogram/distribution.
- **Concrete impl:** every override in `BlockchainLMDB` (`lmdb/db_lmdb.h`; impls in `lmdb/db_lmdb.cpp`).
- **Txn guards (headers):** `db_rtxn_guard` / `db_wtxn_guard` (`blockchain_db.h:1877-1923`), `LockedTXN` (`locked_txn.h:41-54`).
- **No RPC/CLI handlers are defined in this component itself**; it is invoked by `cryptonote_core` (see §4). The base class registers two daemon CLI args only.
- **src/lmdb/ (`lmdb_lib`):** public surface is `lmdb::open_environment`, `lmdb::database` (`src/lmdb/database.h:55,64-141`), `lmdb::table` helpers (`src/lmdb/table.h`), `key_stream`/`value_stream` (`src/lmdb/key_stream.h`, `value_stream.h`). No in-tree linker consumes `lmdb_lib` at this pin (see §4).

## 4. Inbound relations

- **cryptonote_core → BlockchainDB (consensus path).** `cryptonote_core/blockchain.cpp` holds `m_db` and drives the store:
  - `Blockchain::handle_block_to_main_chain` → `m_db->add_block(...)` (`cryptonote_core/blockchain.cpp:4314`).
  - Double-spend reliance is **explicit**: a higher-level per-tx double-spend scan is commented out with "this is not needed, db->add_block() checks for duplicate k_images and fails accordingly" (`cryptonote_core/blockchain.cpp:4227-4229`).
  - `Blockchain::have_tx_keyimg_as_spent` → `m_db->has_key_image(ki)` (`cryptonote_core/blockchain.cpp:130`); also `:2951`, `:3233` (`has_key_images`).
  - `m_db->set_hard_fork(m_hardfork)` (`cryptonote_core/blockchain.cpp:337`) wires the HardFork object that `add_block` advances (`blockchain_db.cpp:302`).
- **tx_pool → BlockchainDB.** `cryptonote_core/tx_pool.cpp` / `.h` use the txpool sub-database APIs (`add_txpool_tx`, `get_txpool_tx_blob`, `txpool_tx_matches_category`) and `LockedTXN` (`locked_txn.h`). (`tx_pool.cpp`, `tx_pool.h` reference `blockchain_db`/`new_db`.)
- **CMake link consumers of `blockchain_db`:** `src/CMakeLists.txt`, `src/cryptonote_core/CMakeLists.txt`, `src/daemon/CMakeLists.txt`, `src/blockchain_utilities/CMakeLists.txt`, `src/debug_utilities/CMakeLists.txt` (grep over `--include=CMakeLists.txt`).
- **src/lmdb/ (`lmdb_lib`) inbound:** none found in-tree. `grep -rn "lmdb_lib"` matches only `src/lmdb/CMakeLists.txt:32-33`; no `namespace lmdb::`/`lmdb::database`/`open_environment` usage exists outside `src/lmdb/`. This loose utility library is unreferenced by the daemon build graph at this pin and is therefore **not consensus-reachable**.

## 5. Outbound relations

- **CMake (`blockchain_db/CMakeLists.txt:36-49`):** `target_link_libraries(blockchain_db PUBLIC common cncrypto cryptonote_basic ringct_basic ${LMDB_LIBRARY} Boost_FILESYSTEM Boost_THREAD ...)`. Note the backend links the **system LMDB** (`${LMDB_LIBRARY}`), not the in-tree `lmdb_lib`.
- **Includes (base):** `string_tools.h`, `cryptonote_basic/cryptonote_format_utils.h`, `profile_tools.h`, `ringct/rctOps.h`, `lmdb/db_lmdb.h` (`blockchain_db.cpp:31-37`); header pulls `crypto/hash.h`, `cryptonote_basic/{blobdatatype,cryptonote_basic,difficulty,hardfork}.h`, `cryptonote_protocol/enums.h`, `common/command_line.h` (`blockchain_db.h:33-42`).
- **Notable outbound calls in base `add_block`/`add_transaction`:** `get_block_hash`, `get_transaction_hash`, `get_transaction_prunable_hash`, `tx_to_blob` (cryptonote_basic), `rct::zeroCommit` for v2 miner outputs (`blockchain_db.cpp:236`), and `m_hardfork->add(blk, prev_height)` (`blockchain_db.cpp:302`).
- **CMake (`src/lmdb/CMakeLists.txt:32-33`):** `lmdb_lib` links `common` + `${LMDB_LIBRARY}` only.

## 6. Key data structures

- **`output_data_t`** (`#pragma pack(1)`): `crypto::public_key pubkey; uint64_t unlock_time; uint64_t height; rct::key commitment;` — returned for every ring member used in input verification (`blockchain_db.h:119-131`). Packing is migration-sensitive; field-for-field this is the consensus-relevant output record.
- **`tx_data_t`** packed `{tx_id, unlock_time, block_id}` (`blockchain_db.h:133-140`).
- **`txpool_tx_meta_t`** packed, `static_assert(sizeof==192)` and `valid_input_verification_id` at offset 160 (`blockchain_db.h:154-195`); relay state is encoded in single bits and decoded by `get_relay_method`/`matches` (`blockchain_db.cpp:78-151`).
- **`alt_block_data_t`** `{height, cumulative_weight, cumulative_difficulty_{low,high}, already_generated_coins}` (`blockchain_db.h:142-149`).
- **LMDB sub-databases** (opened `lmdb/db_lmdb.cpp:1486-1518`), consensus-relevant ones:
  - `m_blocks` (`INTEGERKEY`): height→block blob.
  - `m_block_info` (`INTEGERKEY|DUPSORT|DUPFIXED`): per-height metadata incl. `already_generated_coins`, cumulative difficulty, weights, hash, cumulative rct count.
  - `m_block_heights` (`DUPSORT|DUPFIXED`): hash→height (uniqueness for dup-block check).
  - `m_txs_pruned`/`m_txs_prunable`/`m_txs_prunable_hash`/`m_tx_indices`/`m_tx_outputs`.
  - `m_output_txs` (`DUPSORT|DUPFIXED`): global `output_id`→(tx_hash, local_index).
  - `m_output_amounts` (`DUPSORT|DUPFIXED`): `amount`→(amount_index, output_id, {pubkey,unlock_time,height,[commitment]}). This is the ring-member source.
  - `m_spent_keys` (`DUPSORT|DUPFIXED`): the spent key-image set — the double-spend ledger.
  - `m_hf_versions` (`INTEGERKEY`): height→HF version.
  - `m_properties`: schema "version" (key) and "pruning_seed".
  - `VERSION 5` (`lmdb/db_lmdb.cpp:61`).

## 7. Consensus reachability

**Reachable, on the block-accept write path.** Shortest path: P2P/RPC block → `cryptonote_core` validation → `Blockchain::handle_block_to_main_chain` → `m_db->add_block(...)` (`cryptonote_core/blockchain.cpp:4314`) → base `BlockchainDB::add_block` (`blockchain_db.cpp:250-307`) → per-tx `add_transaction` (`blockchain_db.cpp:182-248`) → for each `txin_to_key`, `add_spent_key(k_image)` (`blockchain_db.cpp:209`) → `BlockchainLMDB::add_spent_key` with `MDB_NODUPDATA` (`lmdb/db_lmdb.cpp:1268`). A duplicate key image throws `KEY_IMAGE_EXISTS` (`lmdb/db_lmdb.cpp:1269-1270`), which aborts the whole block-add transaction — the DB layer is the final, relied-upon double-spend gate (`cryptonote_core/blockchain.cpp:4227`). Read side: `get_output_key`/`get_output_data` feed ring members and commitments into upstream signature/range-proof verification; `has_key_image` answers the spent-set query during tx checking. The component does not itself verify signatures, ranges, or amount balance — those are upstream in `cryptonote_core`/`ringct`. Caps: this is genuinely consensus-reachable, so inflation/double_spend/chain_split are NOT capped to none/low by reachability; they are bounded instead by the counterfactual analysis in §9.

## 8. Trust boundaries & untrusted inputs

Attacker bytes do not enter this component raw; they arrive as already-parsed C++ objects (`block`, `transaction`, `tx_out`, `key_image`) handed down from `cryptonote_core` after structural parse/validation. Entry points where attacker-influenced *values* cross into DB logic:
- **Key images** from `tx.vin` `txin_to_key` reach `add_spent_key` (`blockchain_db.cpp:205-209`) — attacker chooses the 32-byte image.
- **Output pubkeys/commitments/amounts** from `tx.vout` / `rct_signatures.outPk` reach `add_output` (`blockchain_db.cpp:233-245`); for v2 miner txs the commitment is recomputed as `rct::zeroCommit(amount)` (`blockchain_db.cpp:236`).
- **Block header fields** (timestamp, prev hash via parent check) reach `BlockchainLMDB::add_block` (`lmdb/db_lmdb.cpp:775-851`).
- **RPC-shaped reads** with attacker-controlled selectors reach read APIs: `get_txids_loose(txid_template, nbits, max_num_txs)` (`lmdb/db_lmdb.cpp:3144-3194`), `get_output_distribution(amount, from_height, to_height,...)` (`lmdb/db_lmdb.cpp:4391-4435`), `get_output_histogram(...)` (`lmdb/db_lmdb.cpp:4298-4389`), `get_output_key(amounts, offsets,...)` (ring-member fetch). The amount/index/offset arguments originate from tx/RPC bodies upstream.
- **On-disk DB file** is a trust boundary at `open()` (`lmdb/db_lmdb.cpp:1377-1628`): a corrupted/forged local DB is treated as trusted by the node operator; `fixup()` (`blockchain_db.cpp:453-489`) force-re-syncs only the one historic missing-key-image condition.
- The merged `src/lmdb/` lib takes a filesystem path in `open_environment` (`src/lmdb/database.h:55`) but has no daemon caller (see §4) so no network boundary touches it here.

## 9. Per-bug-class risk

### inflation — {sev: low, like: rare, conf: med}
This component records emission inputs but does not *check* them; supply correctness (block reward, `already_generated_coins`, fee/balance) is enforced upstream in `cryptonote_core`. The one supply-shaped computation here is the v2 miner-output commitment `rct::zeroCommit(vout.amount)` with the amount then zeroed (`blockchain_db.cpp:233-240`) — it persists what upstream already validated, it does not gate it.
- `attacker_input:` miner/tx output amounts in `tx.vout` reaching `add_output` (`blockchain_db.cpp:233-245`).
- `effect:` if a wrong/forged commitment were persisted it could let a fabricated output be spent later as a valid ring member (`get_output_key` returns `commitment`, `blockchain_db.h:124-130`, `lmdb/db_lmdb.cpp:3435-3467`).
- `enforcing_check:` `none found` *within this component* — amount/commitment/balance validation is upstream (not in `blockchain_db`); this layer only recomputes the deterministic identity commitment for v2 coinbase (`blockchain_db.cpp:236`).
- `boundary_condition:` v2 coinbase special-case is gated on `tx.version == 2` (`blockchain_db.cpp:233`); general path otherwise. Reachability is real but no in-component check is bypassable to *create* value — hence low, not high (anchored to the counterfactual: removing this layer's behavior does not by itself mint coins because the enforcing checks live upstream).

### double_spend — {sev: med, like: rare, conf: med}
This component IS the final double-spend ledger. The guard is `add_spent_key`'s `MDB_NODUPDATA` put rejecting any already-present key image.
- `attacker_input:` 32-byte `key_image` from `txin_to_key` inputs, forwarded by base `add_transaction` (`blockchain_db.cpp:205-209`).
- `effect:` if a duplicate key image were silently accepted, the same output would be spendable twice = de-facto inflation; the spent-set is exactly what `has_key_image` queries during validation (`lmdb/db_lmdb.cpp:3548-3563`).
- `enforcing_check:` `mdb_cursor_put(m_cur_spent_keys, &zerokval, &k, MDB_NODUPDATA)` → `if (result == MDB_KEYEXIST) throw1(KEY_IMAGE_EXISTS(...))` (`lmdb/db_lmdb.cpp:1268-1270`); upstream `blockchain.cpp:4227` explicitly delegates to it.
- `boundary_condition:` `n/a` — applies to every `txin_to_key` input at every height; no HF/auth gate. Severity med (not crit) because the enforcing check is present and direct; the residual concern is the historic class of bug (`fixup`, `blockchain_db.cpp:460-466`) where key images for output-less txs were *not added* — that was a known omission in the caller logic, now force-re-synced, not an active bypass found here.

### chain_split — {sev: low, like: rare, conf: low}
Storage ordering/encoding (e.g. `output_data_t` packing, difficulty split) must be deterministic across nodes or reads diverge; but block *validity* decisions are upstream.
- `attacker_input:` block/tx fields reaching `add_block`/`add_output` (`blockchain_db.cpp:250-307`, `:233-245`).
- `effect:` divergent persisted values (e.g. mis-decoded commitment/height) feeding upstream validation could split nodes (`get_output_key`, `lmdb/db_lmdb.cpp:3435-3467`).
- `enforcing_check:` deterministic packed structs + fixed schema (`#pragma pack`, `blockchain_db.h:119-149`) and `static_assert` on layouts (`blockchain_db.h:194-195`); migrations are versioned (`lmdb/db_lmdb.cpp:5755-5767`). No attacker-controlled branch alters encoding.
- `boundary_condition:` schema gated by `VERSION 5` / `m_properties["version"]` checked at `open()` (`lmdb/db_lmdb.cpp:61`, `:1552-1602`). Low: no source path shows attacker bytes selecting a divergent encoding at runtime.

### consensus_dos — {sev: med, like: poss, conf: med}
The write path can throw (`DB_ERROR`, `KEY_IMAGE_EXISTS`, `BLOCK_EXISTS`, parent-DNE) which abort a block-add; that is correct rejection, not a wedge. The DoS surface is in *unbounded read loops* reachable via RPC selectors and in mapsize-resize behavior.
- `attacker_input:` `get_txids_loose(txid_template, nbits, max_num_txs)` with attacker template (`lmdb/db_lmdb.cpp:3144-3194`); `get_output_distribution(from_height=0,...)` sizing a vector to chain height (`lmdb/db_lmdb.cpp:4403`); `get_output_histogram` per-output inner loop (`lmdb/db_lmdb.cpp:~4355-4383`).
- `effect:` CPU/memory amplification — a low-`nbits` template matches many txids; a full-range distribution allocates `db_height - from_height` entries; potential node slowdown.
- `enforcing_check:` `get_txids_loose` throws `TX_EXISTS` once matches reach `max_num_txs` **but only when `max_num_txs != 0`** (`lmdb/db_lmdb.cpp:3185-3186`) — caller must pass a cap; `get_output_distribution` early-breaks once `height > to_height` (`lmdb/db_lmdb.cpp:4423`) but still pre-allocates by `from_height` (`:4403`). Mapsize growth is serialized behind `prevent_new_txns`/`wait_no_active_txns` (`lmdb/db_lmdb.cpp:553-619`) — `none found` to bound the *pre-allocation* size in-component.
- `boundary_condition:` these are read APIs reached through daemon RPC; effective gating (rate/limits/`restricted-rpc`) is in the RPC layer, not here (`n/a` in-component). Med severity: amplification is plausible but bounded by DB size and the caller-supplied caps; no halt-of-validation path found.

### theft_keycompromise — {sev: none, like: rare, conf: high}
`non_reachability:` this component stores public outputs, commitments and key images only; it never handles private keys, seeds, or signing material (no spend-key/secret material appears in `blockchain_db.h`/`db_lmdb.cpp`). No code path can leak or weaken a key here.

### privacy_leak — {sev: low, like: poss, conf: low}
The store *holds* the data whose linkage is privacy-sensitive (output→tx mapping, amount indices) and answers ring-member and histogram queries.
- `attacker_input:` RPC-driven reads: `get_output_key`/`get_output_tx_and_index_from_global` (`lmdb/db_lmdb.cpp:3435-3490`), `get_output_histogram`/`get_output_distribution` (`:4298-4435`), `get_txids_loose` (`:3144-3194`).
- `effect:` these expose aggregate output statistics and output→tx linkage that a client could use for chain analysis; no *new* secret is revealed beyond what is inherently public on-chain.
- `enforcing_check:` `none found` in-component for query-pattern privacy; relay-category filtering exists only for txpool blobs (`matches()`, `lmdb/db_lmdb.cpp:1976,1897`) to hide non-broadcast pool txs.
- `boundary_condition:` exposure depends on RPC restriction settings upstream (`n/a` here). Low: the linkage served is intrinsic public chain data, not a stealth/ring secret broken by this layer.

### rpc_wallet_rce_dos — {sev: med, like: poss, conf: med}
Same read surfaces as consensus_dos, viewed from the RPC/wallet angle; plus blob/struct casting from DB values.
- `attacker_input:` RPC bodies selecting amounts/offsets/templates reaching the read APIs above; DB values reinterpret-cast to packed structs (e.g. `(const outkey*)v.mv_data`, `lmdb/db_lmdb.cpp:~4418`, `output_data_t` casts in `get_output_key`).
- `effect:` resource exhaustion (see consensus_dos); struct casts assume on-disk size matches expected layout.
- `enforcing_check:` size guards exist in spots (e.g. pruning-seed size check `throw0` if `v.mv_size != sizeof(uint32_t)`, `lmdb/db_lmdb.cpp:2014`) but several output/struct casts read `mv_data` without an explicit per-read size assert — `none found` uniformly. The DB file is locally trusted, so a malformed value implies local corruption, not remote bytes.
- `boundary_condition:` no auth gate in-component; RPC restriction is upstream (`n/a`). Med: DoS plausible via unbounded reads; RCE not demonstrated because the cast inputs come from the node's own (trusted) DB file, not directly from the wire.

## 10. Open questions / unverified

- **`max_num_txs == 0` in `get_txids_loose`:** in-component the cap is bypassed when the caller passes 0 (`lmdb/db_lmdb.cpp:3185-3186`). Whether any reachable RPC caller passes 0 (unbounded) is a cross-walk question for the RPC component.
- **`get_output_distribution` pre-allocation** by `from_height` (`lmdb/db_lmdb.cpp:4403`) — does the RPC layer clamp `from_height`/restrict this call on public RPC? Cross-walk to rpc.
- **Struct-cast size assumptions:** confirm whether any read path casts an LMDB value of attacker-influenced length without size validation; appears local-DB-only but a full audit of every `(T*)v.mv_data` cast is out of scope for a blind map.
- **Historic missing-key-image class (`fixup`)** (`blockchain_db.cpp:460-489`): the omission was in the caller (output-less tx handling), not visibly in this layer now; confirm the current `add_transaction` always reaches `add_spent_key` for every `txin_to_key` (it does at `blockchain_db.cpp:205-209`) — cross-check against `cryptonote_core` tx admission.
- **`src/lmdb/` `lmdb_lib`** is unreferenced in this build graph at the pin; confirm with the build/CMake cross-walk that no target links it (only its own CMakeLists matched).
- Did not trace upstream signature/range/balance checks — by design this map describes what the store *does*, not cryptographic correctness.

## 11. Provenance

- **Model:** Claude Opus 4.8 (1M context), acting as blind page-build agent.
- **Passes:** one mapping pass; large `lmdb/db_lmdb.cpp` (~197 KB) and its header read via two parallel Explore subagents constrained to those two files; base interface, `blockchain_db.cpp`, `locked_txn.h`, and both `src/lmdb/` headers read directly; consumer relations confirmed by `grep` over `CMakeLists.txt` and `cryptonote_core/`.
- **Files read:** `src/blockchain_db/{blockchain_db.h, blockchain_db.cpp, locked_txn.h, CMakeLists.txt}`, `src/blockchain_db/lmdb/{db_lmdb.cpp, db_lmdb.h}` (via subagents), `src/lmdb/{database.h, transaction.h, CMakeLists.txt}`; plus grep-level reads of `src/cryptonote_core/blockchain.cpp` and CMake files for inbound relations. `testdb.h` and remaining `src/lmdb/` files (`database.cpp, error.*, table.*, key_stream.h, util.h, value_stream.*`) noted by listing/role, not line-by-line.
- **Attestation:** I did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers). All claims derive from source code and in-tree comments at pin `101e607139dd26e1b58006ac1d4b9c86b8c7c418`.
