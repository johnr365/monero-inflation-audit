---
component: cryptonote_core
path: src/cryptonote_core/
owned_paths: ["src/cryptonote_core/**"]
depth: deep
consensus_critical: true
key_symbols:
  - "blockchain.cpp::Blockchain::handle_block_to_main_chain"
  - "blockchain.cpp::Blockchain::check_tx_inputs"
  - "blockchain.cpp::Blockchain::check_tx_input"
  - "blockchain.cpp::Blockchain::check_tx_outputs"
  - "blockchain.cpp::Blockchain::check_for_double_spend"
  - "blockchain.cpp::Blockchain::have_tx_keyimg_as_spent"
  - "blockchain.cpp::Blockchain::validate_miner_transaction"
  - "blockchain.cpp::Blockchain::prevalidate_miner_transaction"
  - "blockchain.cpp::Blockchain::expand_transaction_2"
  - "blockchain.cpp::Blockchain::scan_outputkeys_for_indexes"
  - "blockchain.cpp::Blockchain::handle_alternative_block"
  - "blockchain.cpp::Blockchain::switch_to_alternative_blockchain"
  - "tx_verification_utils.cpp::ver_input_proofs_rings"
  - "tx_verification_utils.cpp::ver_non_input_consensus"
  - "tx_verification_utils.cpp::ver_mixed_rct_semantics"
  - "tx_verification_utils.cpp::make_input_verification_id"
  - "cryptonote_core.cpp::core::check_tx_semantic"
  - "cryptonote_core.cpp::core::check_tx_inputs_keyimages_diff"
  - "cryptonote_core.cpp::core::check_tx_inputs_keyimages_domain"
  - "cryptonote_core.cpp::core::handle_incoming_tx"
  - "tx_pool.cpp::tx_memory_pool::add_tx"
  - "tx_pool.cpp::tx_memory_pool::insert_key_images"
  - "tx_pool.cpp::tx_memory_pool::fill_block_template"
  - "cryptonote_tx_utils.cpp::construct_miner_tx"
risk:
  inflation:           {sev: high, like: rare, conf: med}
  double_spend:        {sev: high, like: rare, conf: med}
  chain_split:         {sev: high, like: rare, conf: med}
  consensus_dos:       {sev: med,  like: poss, conf: med}
  theft_keycompromise: {sev: low,  like: rare, conf: low}
  privacy_leak:        {sev: low,  like: rare, conf: low}
  rpc_wallet_rce_dos:  {sev: med,  like: poss, conf: low}
---

# cryptonote_core

## 1. Purpose
This component is the consensus core of the daemon. It owns the `Blockchain` class (block/tx accept-or-reject decisions, key-image spent tracking, reorganization), the `tx_memory_pool` class (mempool with its own key-image conflict tracking), the `core` orchestrator (P2P/RPC entry points, transaction semantic checks), and the non-input/RingCT verification utilities (`tx_verification_utils.cpp`). Every block and every non-coinbase transaction that enters the node passes through `Blockchain::handle_block_to_main_chain` (blockchain.cpp:3901) and `Blockchain::check_tx_inputs` (blockchain.cpp:3329) here. It is the single point where supply, double-spend, and chain-validity rules are enforced before a block is committed to `BlockchainDB`.

## 2. Key files & symbols
| file | symbol | role | path:line |
|---|---|---|---|
| blockchain.cpp | `Blockchain::handle_block_to_main_chain` | full main-chain block accept path | blockchain.cpp:3901 |
| blockchain.cpp | `Blockchain::check_tx_inputs` (pmax overload) | per-tx input validation + ring-sig verification + double-spend check | blockchain.cpp:3329 |
| blockchain.cpp | `Blockchain::check_tx_input` | per-input: resolve ring members, output-age/unlock checks | blockchain.cpp:3728 |
| blockchain.cpp | `Blockchain::check_tx_outputs` | per-HF output-type / rct-type gating | blockchain.cpp:3063 |
| blockchain.cpp | `Blockchain::check_for_double_spend` | within-block + chain key-image dup detection | blockchain.cpp:2927 |
| blockchain.cpp | `Blockchain::have_tx_keyimg_as_spent` | chain-wide key-image spent query (DB) | blockchain.cpp:123 |
| blockchain.cpp | `Blockchain::validate_miner_transaction` | coinbase reward ≤ base_reward + fee | blockchain.cpp:1379 |
| blockchain.cpp | `Blockchain::prevalidate_miner_transaction` | coinbase shape/overflow/unlock checks | blockchain.cpp:1345 |
| blockchain.cpp | `Blockchain::expand_transaction_2` | reconstruct mixRing/key-images into rctSig | blockchain.cpp:3236 |
| blockchain.cpp | `Blockchain::scan_outputkeys_for_indexes` | resolve ring offsets → output keys/commitments | blockchain.cpp:137 |
| blockchain.cpp | `Blockchain::handle_alternative_block` | alt-chain block intake | blockchain.cpp:1916 |
| blockchain.cpp | `Blockchain::switch_to_alternative_blockchain` | reorg apply via handle_block_to_main_chain | blockchain.cpp:1147 |
| blockchain.cpp | `Blockchain::is_tx_spendtime_unlocked` | unlock_time enforcement | blockchain.cpp:3701 |
| tx_verification_utils.cpp | `ver_input_proofs_rings` | dispatch CLSAG/MLSAG/legacy ring-sig verify | tx_verification_utils.cpp:327 |
| tx_verification_utils.cpp | `ver_non_input_consensus` | size/version/weight/semantics rule battery | tx_verification_utils.cpp:466 |
| tx_verification_utils.cpp | `ver_mixed_rct_semantics` | batched rct semantics (balance/range) | tx_verification_utils.cpp:394 |
| tx_verification_utils.cpp | `make_input_verification_id` | hash(txhash‖mixring) for verify-cache | tx_verification_utils.cpp:374 |
| cryptonote_core.cpp | `core::check_tx_semantic` | overflow/balance(v1)/keyimage-diff battery | cryptonote_core.cpp:832 |
| cryptonote_core.cpp | `core::check_tx_inputs_keyimages_diff` | reject same key-image twice in one tx | cryptonote_core.cpp:1038 |
| cryptonote_core.cpp | `core::check_tx_inputs_keyimages_domain` | key-image in prime-order subgroup | cryptonote_core.cpp:1065 |
| cryptonote_core.cpp | `core::handle_incoming_tx` | P2P/RPC tx entry | cryptonote_core.cpp:781 |
| tx_pool.cpp | `tx_memory_pool::add_tx` | mempool admission + input verify | tx_pool.cpp:137 |
| tx_pool.cpp | `tx_memory_pool::insert_key_images` | mempool key-image conflict ledger | tx_pool.cpp:476 |
| tx_pool.cpp | `tx_memory_pool::fill_block_template` | template selection w/ key-image dedupe | tx_pool.cpp:1619 |
| cryptonote_tx_utils.cpp | `construct_miner_tx` | coinbase construction (reward+fee decompose) | cryptonote_tx_utils.cpp:116 |

## 3. Public surface / entry points
- **Tx intake**: `core::handle_incoming_tx` (cryptonote_core.cpp:781) → `core::add_new_tx` (cryptonote_core.cpp:1079, 1093) → `tx_memory_pool::add_tx` (tx_pool.cpp:137). Reached from RPC and the cryptonote_protocol P2P handler.
- **Block intake**: `core::handle_incoming_block` (cryptonote_core.h:179,183) and `core::add_new_block` (cryptonote_core.cpp:1371) → `Blockchain::add_new_block` (blockchain.cpp:4513,4519) → main: `handle_block_to_main_chain` (blockchain.cpp:3901) / alt: `handle_alternative_block` (blockchain.cpp:1916).
- **Local mining**: `core::handle_block_found` (cryptonote_core.cpp:1297) → `prepare_handle_incoming_blocks` → `Blockchain::add_new_block`.
- **RPC read surface (on `core`/`Blockchain`)**: `Blockchain::get_outs` (blockchain.cpp:2337), `get_output_distribution` (blockchain.cpp:2392), `handle_get_objects` (blockchain.cpp:2232), `find_blockchain_supplement` (blockchain.cpp:2437+), `core::are_key_images_spent` (cryptonote_core.cpp:934), `are_key_images_spent_in_pool` (cryptonote_core.cpp:1003).
- **Sanity check util**: `cryptonote::tx_sanity_check` (tx_sanity_check.cpp:42) — relay-time heuristic on rct decoy recency.
- **Interface**: `i_core_events` (i_core_events.h:37) implemented by `core`.

## 4. Inbound relations
- `cryptonote_protocol` → `core::handle_incoming_tx` / `core::handle_incoming_block` (declared cryptonote_core.h:179-183); protocol handler is held as `m_pprotocol` (cryptonote_core.h:1047).
- `daemon` / `rpc` → `core` RPC accessors (get_outs, are_key_images_spent, get_output_distribution) — declared on `core` (cryptonote_core.cpp:1253-1268, 934).
- `Blockchain` ↔ `tx_memory_pool` mutual reference, constructed safely by `BlockchainAndPool` (blockchain_and_pool.h:52-60).
- `tx_verification_utils.cpp` calls back into `core::check_tx_semantic` and `Blockchain::check_tx_outputs` / `Blockchain::expand_transaction_2` (tx_verification_utils.cpp:290,294,55).

## 5. Outbound relations
- CMake `target_link_libraries(cryptonote_core PUBLIC version common cncrypto blockchain_db ringct device hardforks …)` (CMakeLists.txt:48-62).
- `#include "ringct/rctSigs.h"` for `verRctSemanticsSimple`/`verRctNonSemanticsSimple`/`verRct` (tx_verification_utils.cpp:36, called at :87,156,411,418,456).
- `#include "blockchain.h"`, `cryptonote_core.h`, `tx_verification_utils.h` (tx_verification_utils.cpp:32-34).
- `#include "hardforks/hardforks.h"` for HF gate constants (tx_verification_utils.cpp:35).
- `Blockchain` → `BlockchainDB` (`m_db`): `has_key_image`/`has_key_images` (blockchain.cpp:130,3233), `get_output_key` (blockchain.cpp:171,225), `add_block` (blockchain.cpp:4314), `tx_exists` (blockchain.cpp:120,4138).
- `cryptonote_tx_utils.cpp::construct_miner_tx` → `get_block_reward` (cryptonote_tx_utils.cpp:133), device layer `hw::get_device` (cryptonote_tx_utils.cpp:121).

## 6. Key data structures
- `pool_supplement` (tx_verification_utils.h:90-98): `txs_by_txid` map TXID→(transaction,blob) feeding block-attached txs that skipped the mempool; `nic_verified_hf_version` caches that non-input consensus passed for a HF version (set at tx_verification_utils.cpp:489, trusted at :476-477). **Field-level consensus relevance**: a stale/incorrect `nic_verified_hf_version` would skip the rule battery — guarded by the comment-documented contract "set this field to zero if you add an unverified tx" (tx_verification_utils.h:96-97).
- `tx_memory_pool::key_images_container` = `unordered_map<key_image, unordered_set<hash>>` (tx_pool.h:643), member `m_spent_key_images` (tx_pool.h:654). Maps a key-image to the set of pool txids spending it; multiple txids per key-image are only admitted for `relay_method::block` (tx_pool.cpp:486-493).
- `txpool_tx_meta_t` carries `valid_input_verification_id`, `max_used_block_height/id`, `double_spend_seen`, `kept_by_block` (used at tx_pool.cpp:227-250, 317-323).
- `block_verification_context` / `tx_verification_context` (from cryptonote_basic) — failure flags set throughout (`m_double_spend`, `m_overspend`, `m_invalid_input`, `m_too_big`, `m_bad_pow`).
- `key_images_container keys` local to a block accept, fed by `check_for_double_spend` (blockchain.cpp:2927-2985) — note this in-block dedupe is currently dead-coded in the main accept path (see §7).

## 7. Consensus reachability
Directly consensus-reachable; this is THE accept/reject point.
- **Block path**: `add_new_block` (blockchain.cpp:4519) → `handle_block_to_main_chain` (blockchain.cpp:3901). Inside: prev_id match (:3916), HF `m_hardfork->check` (:3938), timestamp (:3950), PoW `check_hash` (:4019), checkpoint (:4030-4038), `prevalidate_miner_transaction` (:4047), `ver_non_input_consensus(pool_supplement)` (:4061), per-tx `check_tx_inputs` (:4245), `validate_miner_transaction` (:4278), then `m_db->add_block` (:4314) which throws `KEY_IMAGE_EXISTS` (:4316) — the DB-level final double-spend gate.
- **Tx path (mempool)**: `add_tx` → `ver_non_input_consensus` (tx_pool.cpp:160) → `have_tx_keyimges_as_spent` (tx_pool.cpp:209) → `check_tx_inputs` (tx_pool.cpp:229) → `insert_key_images` (tx_pool.cpp:257,327).
- **Reorg**: `switch_to_alternative_blockchain` (blockchain.cpp:1147) pops main blocks and re-applies alt blocks through `handle_block_to_main_chain`, so reorged blocks get full `check_tx_inputs` re-validation. `handle_alternative_block` itself does NOT call `check_tx_inputs` on the alt block's txs (only `ver_non_input_consensus` on its pool supplement) — full input validation is deferred to the reorg apply.

## 8. Trust boundaries & untrusted inputs
- **Tx wire blob** (P2P/RPC): `core::handle_incoming_tx` parses `tx_blob` via `parse_and_validate_tx_from_blob` (cryptonote_core.cpp:799); size-capped by `get_max_tx_size()` (cryptonote_core.cpp:789).
- **Block wire blob** (P2P): parsed in `prepare_handle_incoming_blocks` / `core::handle_incoming_block` (blockchain.cpp:4891; cryptonote_core.h:179).
- **Block-attached txs** that skip the mempool: `pool_supplement.txs_by_txid` (tx_verification_utils.h:90), consumed in `handle_block_to_main_chain` (blockchain.cpp:4179-4188).
- **RPC bodies**: `get_outs` request offsets (blockchain.cpp:2337), `get_output_distribution` (blockchain.cpp:2392), key-image-spent queries (cryptonote_core.cpp:934,1003).
- All attacker bytes are funneled into the txin_to_key fields (`k_image`, `key_offsets`, `amount`) and rctSig fields, which drive `scan_outputkeys_for_indexes` (blockchain.cpp:137) and the ring/range proofs.

## 9. Per-bug-class risk

### inflation — {sev: high, like: rare, conf: med}
- `attacker_input:` coinbase `vout` amounts and tx fees inside a candidate block; `b.miner_tx.vout` summed at blockchain.cpp:1384-1385; fee_summary accumulated at blockchain.cpp:4260.
- `effect:` if reward accounting were wrong, a miner could emit more XMR than `base_reward + fee` — the supply-cap break (blockchain.cpp:1413-1417).
- `enforcing_check:` `validate_miner_transaction` rejects `base_reward + fee < money_in_use` (blockchain.cpp:1413) and from `HF_VERSION_EXACT_COINBASE` requires exact equality (blockchain.cpp:1419-1426); `check_outs_overflow` in `prevalidate_miner_transaction` (blockchain.cpp:1367); for non-coinbase txs, balance is enforced cryptographically by `ver_mixed_rct_semantics` → `verRctSemanticsSimple` (tx_verification_utils.cpp:411,456) and v1 `amount_in > amount_out` (cryptonote_core.cpp:883). `already_generated_coins` capped at `MONEY_SUPPLY` to avoid overflow (blockchain.cpp:4297).
- `boundary_condition:` HF-gated: exact-coinbase from `HF_VERSION_EXACT_COINBASE` (blockchain.cpp:1419); v1 plaintext-balance branch only when `tx.version == 1` (cryptonote_core.cpp:877); rct balance always for v≥2. Severity is high by counterfactual (absence of validate_miner_transaction would permit unbounded emission) but likelihood rare — the checks are present and the rct balance proof is delegated to the ringct lib (out of this component's correctness scope).

### double_spend — {sev: high, like: rare, conf: med}
- `attacker_input:` `txin_to_key.k_image` in a relayed tx or block tx (blockchain.cpp:3483; cryptonote_core.cpp:1043).
- `effect:` spending an already-spent output twice would be de-facto inflation if the key-image were accepted (blockchain.cpp:3488-3493).
- `enforcing_check:` three layers — (1) chain-wide `have_tx_keyimg_as_spent` in `check_tx_inputs` (blockchain.cpp:3488) backed by `m_db->has_key_image`; (2) within-tx dup `core::check_tx_inputs_keyimages_diff` (cryptonote_core.cpp:1044); (3) DB-atomic final gate `m_db->add_block` throwing `KEY_IMAGE_EXISTS` caught at blockchain.cpp:4316. The mempool adds `have_tx_keyimges_as_spent` (tx_pool.cpp:209) and `insert_key_images` conflict ledger (tx_pool.cpp:476-493). Note the in-memory `check_for_double_spend` (blockchain.cpp:2927) is commented-out in the main accept loop (blockchain.cpp:4227-4233), with the DB layer cited as the authoritative dedupe.
- `boundary_condition:` n/a — key-image spent-check is unconditional across all HF versions; sorted-input rule (blockchain.cpp:3454-3471) is HF≥7. Counterfactual severity high; likelihood rare given the DB gate is the last line and is atomic.

### chain_split — {sev: high, like: rare, conf: med}
- `attacker_input:` a block whose validity depends on a HF-gated rule (rct type, ring size, output type, tx version) — fields in `tx.rct_signatures.type` / `vin` / `vout` reaching `check_tx_outputs` (blockchain.cpp:3063) and `check_tx_inputs` mixin logic (blockchain.cpp:3364-3434).
- `effect:` if two node versions disagreed on accept/reject, the chain forks (blockchain.cpp:3155-3176 grandfather list shows how a divergence was historically patched).
- `enforcing_check:` HF gates everywhere keyed off `m_hardfork->get_current_version()` (blockchain.cpp:3342) and `hf_version` thresholds (`HF_VERSION_CLSAG`, `HF_VERSION_BULLETPROOF_PLUS`, `HF_VERSION_SAME_MIXIN`, etc., blockchain.cpp:3119-3209); block-level `m_hardfork->check(bl)` (blockchain.cpp:3938); `verID` verify-cache keyed on hash(txhash‖mixring) with explicit `untested_tx` guard (tx_verification_utils.cpp:340-341).
- `boundary_condition:` every gate is HF-version conditional. Counterfactual high (divergent rule = split); likelihood rare because the rule set is shared source and gates are explicit.

### consensus_dos — {sev: med, like: poss, conf: med}
- `attacker_input:` a malformed but parseable block/tx that reaches deep validation — e.g. oversized tx blobs, crafted `key_offsets` causing many DB lookups via `scan_outputkeys_for_indexes` (blockchain.cpp:137-265), or pruned-tx edge cases (tx_verification_utils.cpp:49).
- `effect:` CPU/IO amplification or rejection of valid chains (liveness), not a supply break.
- `enforcing_check:` size/weight caps `get_max_tx_size`/`get_transaction_weight_limit` (tx_verification_utils.cpp:266-287,318-325); `MAX_TX_EXTRA_SIZE` (tx_pool.cpp:186); pruned-tx asserts (tx_verification_utils.cpp:49,95); the `verID` cache avoids re-verifying ring sigs (blockchain.cpp:3526-3541); batch rct verify (tx_verification_utils.cpp:453-461). `none found` for an explicit cap on per-input DB output-lookup fan-out beyond ring-size limits — bounded indirectly by mixin/ring-size rules (blockchain.cpp:3425-3434).
- `boundary_condition:` weight limit HF-gated at `HF_VERSION_PER_BYTE_FEE` (tx_verification_utils.cpp:282,321). Med severity: a wedged validation halts the node but the size/weight gates bound worst-case work; poss likelihood since attacker bytes reach the loop.

### theft_keycompromise — {sev: low, like: rare, conf: low}
- `attacker_input:` n/a for this component — it does not hold or derive spend keys; `construct_miner_tx`/`construct_tx*` (cryptonote_tx_utils.cpp:116,254) build txs but consume keys provided by the wallet layer.
- `effect:` n/a.
- `enforcing_check:` n/a — key custody and stealth-address derivation live in `crypto`/`device`/wallet, not here.
- `boundary_condition:` n/a. Low/rare: no attacker path to private keys through these symbols; `construct_*` are construction helpers invoked by trusted callers, not from untrusted wire input.

### privacy_leak — {sev: low, like: rare, conf: low}
- `attacker_input:` RPC `get_outs`/`get_output_distribution` requests (blockchain.cpp:2337,2392) and key-image-spent RPC (cryptonote_core.cpp:934,1003); pool query `check_for_key_images` filters by `relay_category::broadcasted` (tx_pool.cpp:1358-1362) so stem/local txs are not revealed.
- `effect:` could aid linking/deanonymization if pool relay state or spent state leaked beyond intended visibility.
- `enforcing_check:` relay-category filtering in pool queries (tx_pool.cpp:1358-1362); `have_tx` gated by `relay_category` (tx_pool.cpp:1400). Cryptographic privacy (ring/stealth/amounts) is enforced in ringct/crypto, out of this component's scope (deny-read on research papers).
- `boundary_condition:` relay-method state machine (tx_pool.cpp:486-493,295-301). Low/rare: leak surface here is metadata-level and category-filtered; the ring/stealth math is not in this subdir.

### rpc_wallet_rce_dos — {sev: med, like: poss, conf: low}
- `attacker_input:` RPC request bodies into `core`/`Blockchain` read handlers (`get_outs` offsets blockchain.cpp:2337; `find_blockchain_supplement` qblock_ids blockchain.cpp:2437; `handle_get_objects` blockchain.cpp:2232) and tx/block blobs (cryptonote_core.cpp:781,799).
- `effect:` resource exhaustion / malformed-request DoS on a daemon (not RCE observed in this component — parsing delegates to epee/serialization).
- `enforcing_check:` blob size caps (cryptonote_core.cpp:789); `max_block_count`/`max_tx_count` bounds in supplement (blockchain.cpp:2789 signature); `TRY_ENTRY`/`CATCH_ENTRY` exception guards (cryptonote_core.cpp:785,829). `none found` for explicit per-request CPU budget on output-distribution scans.
- `boundary_condition:` some handlers are restricted/unrestricted RPC (gate lives in the `rpc` component, not here — `n/a` at this boundary). Med/poss: untrusted bytes reach these handlers; confidence low because the bound depends on serialization-layer limits outside this subdir.

## 10. Open questions / unverified
- **Dead in-block double-spend check**: `check_for_double_spend` (blockchain.cpp:2927) is commented out of the main accept loop (blockchain.cpp:4227-4233) with the claim that `m_db->add_block` (`KEY_IMAGE_EXISTS`) covers it. Worth a cross-walk to `blockchain_db`/`lmdb` to confirm `add_block` rejects a key-image duplicated *within the same block batch* (not only against prior blocks), since `check_tx_inputs`'s `have_tx_keyimg_as_spent` only checks already-committed state.
- **`nic_verified_hf_version` cache trust**: `ver_non_input_consensus(pool_supplement)` (tx_verification_utils.cpp:472-492) skips re-verification when the cached HF version matches. The correctness rests on every producer of a `pool_supplement` honoring the "set to zero if unverified" contract (tx_verification_utils.h:96-97); the set of producers needs a cross-component trace (cryptonote_protocol fluffy-block assembly).
- **`verID` verify-cache soundness**: the cache short-circuits ring-sig verification when `make_input_verification_id` (hash of txhash‖dereferenced mixring) matches (blockchain.cpp:3526-3541; tx_verification_utils.cpp:374-392). The `untested_tx` guard (tx_verification_utils.cpp:340) bounds it to known rct types; whether a reorg can present a *stale* matching verID with a different effective ring is the documented concern in the in-tree comment (tx_verification_utils.cpp:329-339) — cross-walk with how `valid_input_verification_id` is persisted in `txpool_tx_meta_t` and reset on reorg.
- **kept_by_block bypass**: txs from a popped block bypass mempool double-spend/fee checks (tx_pool.cpp:204-218,174) and are admitted as `verifivation_impossible` on input-check failure (tx_pool.cpp:235-270). The safety relies on those txs only re-entering via reorg where `handle_block_to_main_chain` re-validates — needs confirmation that no relay path can promote a kept_by_block tx to broadcast without re-validation.
- **rct balance correctness** is delegated to `ringct` (`verRctSemanticsSimple`); per deny-read, cryptographic-correctness of that proof is out of scope for this map. The boundary (this component trusts ringct's verdict) is the load-bearing assumption for the `inflation` label.

## 11. Provenance
- Model: Claude Opus 4.8 (1M context). Single blind pass over the isolated source at pin 101e607139dd26e1b58006ac1d4b9c86b8c7c418.
- Files read in full or in consensus-relevant part: `CMakeLists.txt`, `tx_verification_utils.cpp/.h`, `tx_sanity_check.cpp`, `i_core_events.h`, `blockchain_and_pool.h`, and targeted regions of `blockchain.cpp` (have_tx/keyimg, scan_outputkeys_for_indexes, prevalidate/validate_miner_transaction, check_tx_inputs (both overloads), check_tx_outputs, check_for_double_spend, expand_transaction_2, check_tx_input, is_tx_spendtime_unlocked, handle_block_to_main_chain), `cryptonote_core.cpp` (check_tx_semantic, key-image diff/domain checks, handle_incoming_tx, add_new_tx), `tx_pool.cpp` (add_tx, insert_key_images, prune), and `cryptonote_tx_utils.cpp` (construct_miner_tx). Two Explore sub-agents mapped, source-only, the tx_pool public surface/structures and the alt-block/reorg paths; their cited line numbers were folded in.
- Severity anchored to the risk-taxonomy counterfactual (impact if the specific enforcing check were absent), resisting over-assignment: consensus-class labels are `high` by counterfactual but `rare`/`med-conf` because the enforcing checks are present and the cryptographic verdicts are delegated to out-of-scope components.
- Attestation: I did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/experiments/repro/gpt-5.5-retest/research papers). Derived entirely from source code and in-tree comments.
