# cryptonote_core — deep symbol annex

Second cross-checking pass, blind (source + in-tree comments only) at pin
`101e607139dd26e1b58006ac1d4b9c86b8c7c418`. Paths relative to `src/cryptonote_core/`.
This is a **coverage map of where the accept/reject decision is made and what each symbol
enforces**, not a proof of correctness. RingCT/CLSAG cryptographic correctness is delegated to
the `ringct` component and is out of scope for this map.

---

## A. Call-chain table — down to the block/tx accept-or-reject decision

### A.1 Block accept path (P2P / RPC / local mining → committed block)

| # | caller (file:line) | callee | decision / effect |
|---|---|---|---|
| 1 | `core::add_new_block` (cryptonote_core.cpp:1371) | `Blockchain::add_new_block` | dispatch into consensus storage |
| 2 | `Blockchain::add_new_block` (blockchain.cpp:4519) → `handle_block_to_main_chain(bl,id,bvc,extra_block_txs)` (blockchain.cpp:4548) | `handle_block_to_main_chain` | enters the full main-chain accept routine |
| 3 | `handle_block_to_main_chain` (blockchain.cpp:3916) | prev_id == top_hash | **REJECT** if block does not extend the tip (`bvc.m_verifivation_failed`) |
| 4 | …(blockchain.cpp:3938) | `m_hardfork->check(bl)` | **REJECT** wrong block major version for the active HF |
| 5 | …(blockchain.cpp:3950) | `check_block_timestamp` | **REJECT** timestamp below median / >2h future (blockchain.cpp:3847,3828) |
| 6 | …(blockchain.cpp:~4019) | `check_hash` PoW vs `current_diffic` (blockchain.cpp:3966) | **REJECT** insufficient PoW (skipped only under `fast_check`/per-block-checkpoint) |
| 7 | …(blockchain.cpp:4047) | `prevalidate_miner_transaction` | **REJECT** coinbase shape/height/unlock/overflow/output-type (blockchain.cpp:1345) |
| 8 | …(blockchain.cpp:4061) | `ver_non_input_consensus(extra_block_txs,…)` | **REJECT** any block-supplement tx failing the non-input rule battery (tx_verification_utils.cpp:472) |
| 9 | …(blockchain.cpp:4138) | `m_db->tx_exists(tx_id)` | **REJECT** block re-including a tx already on chain |
| 10 | …(blockchain.cpp:4172) | `m_tx_pool.take_tx` / `extra_block_txs.txs_by_txid` (blockchain.cpp:4179) | gather tx body+weight+fee; **REJECT** if a referenced txid is neither in pool nor supplement (blockchain.cpp:4198) |
| 11 | …(blockchain.cpp:4245) | `check_tx_inputs(tx,tvc,valid_input_verification_id)` (pmax=NULL overload) | **REJECT** bad inputs: double-spend, ring sig, mixin, unlock, age (blockchain.cpp:3329) |
| 12 | …(blockchain.cpp:4278) | `validate_miner_transaction` | **REJECT** coinbase emission > base_reward+fee (blockchain.cpp:1379) |
| 13 | …(blockchain.cpp:4314) | `m_db->add_block(…, txs)` | **ACCEPT & COMMIT**; throws `KEY_IMAGE_EXISTS`, caught (blockchain.cpp:4316) → **REJECT** at the atomic DB gate |

Note (cross-check confirmed): the in-memory `check_for_double_spend(tx, keys)` (blockchain.cpp:2927)
is **commented out** of this loop (blockchain.cpp:4228-4233) — the in-tree comment states
`db->add_block()` checks for duplicate k_images. So within-block / within-batch double-spend rejection
is delegated to step 13. See §C open item OQ-1.

### A.2 check_tx_inputs internal chain (per non-coinbase tx) — blockchain.cpp:3329

| caller (file:line) | callee | property gate |
|---|---|---|
| check_tx_inputs (blockchain.cpp:3344-3355) | min-2-outputs (HF≥`HF_VERSION_MIN_2_OUTPUTS`) | **REJECT** v≥2 tx with <2 outputs |
| …(blockchain.cpp:3359-3434) | mixin / ring-size battery | **REJECT** ring size below/above HF-required min, varying mixin (HF≥`HF_VERSION_SAME_MIXIN`) |
| …(blockchain.cpp:3437-3450) | tx version min/max vs HF | **REJECT** version outside `[min_tx_version, max_tx_version]` |
| …(blockchain.cpp:3454-3471) | sorted, strictly increasing key-images (HF≥7) | **REJECT** unsorted/duplicate-adjacent inputs |
| …(blockchain.cpp:3488) | `have_tx_keyimg_as_spent(in_to_key.k_image)` | **REJECT** key-image already spent on chain → `tvc.m_double_spend` |
| …(blockchain.cpp:3503) | `check_tx_input(...)` → `scan_outputkeys_for_indexes` (blockchain.cpp:137,3770) | **REJECT** ring offset doesn't resolve / wrong key count / output too young (unlock) |
| …(blockchain.cpp:3520-3521) | min output age (HF≥`HF_VERSION_ENFORCE_MIN_AGE`) | **REJECT** spends an output younger than `CRYPTONOTE_DEFAULT_TX_SPENDABLE_AGE` |
| …(blockchain.cpp:3530-3534) | verID cache: `make_input_verification_id` == prior valid id | **SKIP** ring-sig re-verify on cache hit (returns true) |
| …(blockchain.cpp:3549) | `ver_input_proofs_rings(tx, pubkeys)` (tx_verification_utils.cpp:327) | **REJECT** ring signature (CLSAG/MLSAG/legacy) invalid |

### A.3 ver_input_proofs_rings → ringct (tx_verification_utils.cpp:327)

| caller (file:line) | callee | gate |
|---|---|---|
| ver_input_proofs_rings (tx_verification_utils.cpp:340-341) | `untested_tx` VER_ASSERT | **REJECT** any tx.version>2 or rct type > BulletproofPlus (cache-soundness guard) |
| …(tx_verification_utils.cpp:345) | `tx_ver_legacy_ring_sigs` → `crypto::check_ring_signature` (tx_verification_utils.cpp:198) | v1 ring sig verify |
| …(tx_verification_utils.cpp:355,361) | `expand_tx_and_ver_(full_)rct_non_sem` → `Blockchain::expand_transaction_2` (tx_verification_utils.cpp:55,103; blockchain.cpp:3236) | reconstruct mixRing+key-images into rctSig, assert `rv.mixRing == mix_ring` (tx_verification_utils.cpp:61) and per-input key-image match (tx_verification_utils.cpp:68-83), then `verRctNonSemanticsSimple`/`verRct` (tx_verification_utils.cpp:87,156) |

### A.4 Non-input consensus rule battery — ver_non_input_consensus_templated (tx_verification_utils.cpp:249)

| rule (file:line) | gate |
|---|---|
| Rule 1 (tx_verification_utils.cpp:266) | **REJECT** blob_size > `get_max_tx_size()` |
| Rule 2/3 (tx_verification_utils.cpp:274) | **REJECT** tx.version==0 or > HF max |
| Rule 4 (tx_verification_utils.cpp:282) | **REJECT** tx_weight > limit (HF≥`HF_VERSION_PER_BYTE_FEE`) |
| Rule 5 (tx_verification_utils.cpp:290) | `core::check_tx_semantic` (cryptonote_core.cpp:832) |
| Rule 6 (tx_verification_utils.cpp:294) | `Blockchain::check_tx_outputs` (blockchain.cpp:3063) — per-HF output/rct-type gating |
| Rule 7 (tx_verification_utils.cpp:303) | `ver_mixed_rct_semantics` → `verRctSemanticsSimple`/`verRct` balance+range (tx_verification_utils.cpp:411,418,456) |

### A.5 Mempool tx accept path (P2P/RPC relayed tx)

| caller (file:line) | callee | gate |
|---|---|---|
| `core::handle_incoming_tx` (cryptonote_core.cpp:781) | parse + size cap `get_max_tx_size` (cryptonote_core.cpp:789,799) | **REJECT** oversized/malformed blob |
| → `core::add_new_tx` (cryptonote_core.cpp:1079) → `tx_memory_pool::add_tx` (tx_pool.cpp:137) | | |
| add_tx (tx_pool.cpp:160) | `ver_non_input_consensus(tx,…)` (skipped iff `version==nic_verified_hf_version`) | **REJECT** non-input rule failure |
| add_tx (tx_pool.cpp:174) | `check_fee` (skipped for kept_by_block) | **REJECT** fee too low |
| add_tx (tx_pool.cpp:209) | `have_tx_keyimges_as_spent(tx,id)` (skipped for kept_by_block) | **REJECT** chain/pool key-image already spent → `tvc.m_double_spend` |
| add_tx (tx_pool.cpp:229) | `check_tx_inputs(…)` | **REJECT** bad inputs (kept_by_block failure tolerated, stored as re-verifiable) |
| add_tx (tx_pool.cpp:257,327) | `insert_key_images(tx,id,tx_relay)` (tx_pool.cpp:476) | record key-image→txid; multi-txid per key-image only for `relay_method::block` |

---

## B. Per-symbol risk rows (property in my own words)

| symbol (file:line) | property it ENFORCES or ASSUMES | risk class if it failed |
|---|---|---|
| `Blockchain::handle_block_to_main_chain` (blockchain.cpp:3901) | The sole main-chain block accept routine: a block is committed only after prev_id/HF/timestamp/PoW/coinbase/non-input/per-tx-input/miner-reward all pass; on any failure it rolls back (`return_txs_to_pool`) and sets `m_verifivation_failed`. **Assumes** every gate below is individually sound and that `m_db->add_block` is the atomic last word on key-image uniqueness. | chain_split / inflation / double_spend |
| `Blockchain::add_new_block` (blockchain.cpp:4513,4519) | Computes block id and routes to the main-chain accept (or, for non-extending blocks, the alt-chain path). **Assumes** the id is the canonical hash used downstream for dedupe. | chain_split |
| `Blockchain::check_tx_inputs` (pmax overload, blockchain.cpp:3329) | For one non-coinbase tx: enforces output count, mixin/ring-size, version bounds, sorted unique inputs, on-chain key-image-not-spent, ring-member resolution, min output age, then ring-signature validity (or verID-cache hit). Returns false ⇒ tx (and its block) rejected. **Assumes** `have_tx_keyimg_as_spent` reflects committed chain state and that the verID cache never yields a false positive. | double_spend / inflation / chain_split |
| `Blockchain::check_tx_input` (blockchain.cpp:3728) | Resolves each ring offset to a real on-chain output key+commitment via `scan_outputkeys_for_indexes`, enforces the per-output unlock_time (`is_tx_spendtime_unlocked`, blockchain.cpp:3748), and checks key_offsets count == resolved key count. **Assumes** the DB output index → key mapping is faithful. | inflation / consensus_dos |
| `Blockchain::scan_outputkeys_for_indexes` (blockchain.cpp:137) | Translates relative `key_offsets` into absolute output indices and fetches their keys/commitments from `BlockchainDB`. **Assumes** offset decoding matches consensus and that out-of-range offsets fail the visitor. | inflation / consensus_dos |
| `Blockchain::have_tx_keyimg_as_spent` (blockchain.cpp:123) | Returns whether a key-image is recorded as spent in the committed chain (`m_db->has_key_image`). This is the chain-wide double-spend oracle. **Assumes** the DB spent-set is complete and updated atomically with block commit. | double_spend |
| `Blockchain::expand_transaction_2` (blockchain.cpp:3236) | Reconstructs the rctSig's `mixRing`, per-input key-images (`II`/`CLSAG.I`), and prefix-hash message from the dereferenced ring before verification — for exactly the supported rct types, asserting on any unsupported type. **Assumes** the caller re-checks `rv.mixRing == mix_ring` and key-image equality (done in tx_verification_utils.cpp:61,68-83); a mismatch here would let a signature be checked against a different ring than the one referenced. | inflation / double_spend |
| `Blockchain::validate_miner_transaction` (blockchain.cpp:1379) | Coinbase emission cap: rejects when `base_reward + fee < money_in_use` (blockchain.cpp:1413); from `HF_VERSION_EXACT_COINBASE` requires exact equality (blockchain.cpp:1419-1426); HF3 requires decomposed amounts. This is the **supply-cap enforcement point**. **Assumes** `get_block_reward` and `fee_summary` (accumulated at blockchain.cpp:4260) are correct. | inflation |
| `Blockchain::prevalidate_miner_transaction` (blockchain.cpp:1345) | Coinbase shape: exactly one `txin_gen` input, version gate, no RingCT sigs in coinbase (HF≥`HF_VERSION_REJECT_SIGS_IN_COINBASE`), `vin[0].height == height`, `unlock_time == height + CRYPTONOTE_MINED_MONEY_UNLOCK_WINDOW`, output non-overflow (`check_outs_overflow`), valid output types. **Assumes** these structural checks precede the reward-amount check. | inflation / consensus_dos |
| `core::check_tx_semantic` (cryptonote_core.cpp:832) | Per-tx semantic battery: non-empty/supported inputs, valid outputs, `outPk.size()==vout.size()` (v>1), `check_money_overflow`, **v1 plaintext balance `amount_in > amount_out`** (cryptonote_core.cpp:883), within-tx key-image uniqueness, ring-member-offset nonzero, key-image domain, output types. **Assumes** for v≥2 the balance is instead enforced cryptographically downstream (Rule 7). | inflation / double_spend |
| `core::check_tx_inputs_keyimages_diff` (cryptonote_core.cpp:1038) | Within a single tx, no key-image appears twice (set-insert dedupe). Blocks a tx from self-double-spending one output across two of its own inputs. | double_spend |
| `core::check_tx_inputs_keyimages_domain` (cryptonote_core.cpp:1065) | Each key-image is a non-identity point of the prime-order subgroup (`l·KI == identity`, `KI != identity`). Rejects torsion/identity key-images that could otherwise let two distinct images map to one spendable output. | double_spend / inflation |
| `core::handle_incoming_tx` (cryptonote_core.cpp:781) | Untrusted tx-blob ingress: parses, caps size, wraps in TRY/CATCH, routes to the pool. The trust boundary where attacker bytes first enter consensus. **Assumes** parse failures and oversize are rejected before any state mutation. | rpc_wallet_rce_dos / consensus_dos |
| `ver_input_proofs_rings` (tx_verification_utils.cpp:327) | Dispatches to the correct ring-sig verifier by tx.version/rct type and **hard-asserts an `untested_tx` guard** (tx_verification_utils.cpp:340) so the verID cache is never reused for an rct type whose ring-binding hasn't been vetted. **Assumes** the documented invariant (the verID hash binds txhash ⊕ dereferenced mixRing) holds for every enabled type. | double_spend / inflation |
| `ver_non_input_consensus` (pool_supplement overload, tx_verification_utils.cpp:472) | Runs Rules 1-7 over every supplement tx, **unless** `ps.nic_verified_hf_version == hf_version` (cache short-circuit, tx_verification_utils.cpp:476). **Assumes** every producer of a `pool_supplement` honors the contract "set nic_verified_hf_version to 0 if you add an unverified tx" — otherwise the whole battery is skipped. | chain_split / inflation / consensus_dos |
| `ver_mixed_rct_semantics` (tx_verification_utils.cpp:394) | Per-rct-type semantics: canonical bulletproof(+)-layout check, then balance+range via `verRctSemanticsSimple` (batched) / `verRct`. This is the **value-conservation gate for v≥2 txs** — the cryptographic analogue of v1's `amount_in>amount_out`. **Assumes** the ringct lib's verdict is correct (delegated, out of scope). | inflation |
| `make_input_verification_id` (tx_verification_utils.cpp:374) | Computes `H(domain ‖ txhash ‖ serialized dereferenced mixRing)` used as the verify-cache key. **Assumes** this hash uniquely binds the tx to the exact ring members validated, so a cache hit can safely skip re-verification. | double_spend |
| `tx_memory_pool::add_tx` (tx_pool.cpp:137) | Mempool admission: non-input rules, fee, extra-size, unlock-time, chain/pool double-spend, input check, key-image insert. For `kept_by_block` txs it deliberately **bypasses** fee/double-spend/unlock checks and stores input-check failures as re-verifiable. **Assumes** kept_by_block txs only re-enter via reorg, where `handle_block_to_main_chain` fully re-validates. | double_spend / consensus_dos |
| `tx_memory_pool::have_tx_keyimges_as_spent` (tx_pool.cpp:1407) | Pool-level double-spend oracle: true if any of the tx's key-images is held by another pool txid (or by this same txid once it's broadcast). Relay-category aware (tx_pool.cpp:1430). | double_spend |
| `tx_memory_pool::insert_key_images` (tx_pool.cpp:476) | Records key-image→txid in `m_spent_key_images`; **enforces at most one txid per key-image unless `relay_method::block`** (tx_pool.cpp:486-493). The mempool's conflict ledger. | double_spend |
| `tx_memory_pool::fill_block_template` (tx_pool.cpp:1619) | Block-template construction selects pool txs while de-duplicating key-images; relevant to a miner, not to validation of received blocks. | double_spend (local-mining hygiene) |

---

## C. Open questions / discrepancies vs the breadth page (cross-walk)

The independent trace **agrees with `out/components/cryptonote_core.md`** on every required accept-path
symbol, the three double-spend layers, the supply-cap point, and the dead `check_for_double_spend`.
Line citations match. Items worth carrying to the cross-walk:

- **OQ-1 (matches breadth §10):** within-a-single-block / within-the-same-DB-batch key-image
  duplication is enforced **only** by `m_db->add_block` throwing `KEY_IMAGE_EXISTS` (blockchain.cpp:4316),
  because `have_tx_keyimg_as_spent` (blockchain.cpp:3488) only queries *already-committed* state and
  the in-memory `check_for_double_spend` is commented out (blockchain.cpp:4228). Confirming that
  `add_block` rejects a key-image duplicated across two txs **inside the same block batch** (not just
  vs prior blocks) requires a `blockchain_db`/`lmdb` cross-walk — outside this component. I could not
  close this from cryptonote_core source alone, but I found **no missing in-component check** that
  would constitute a live candidate (the DB gate is the documented authority).
- **OQ-2 (matches breadth §10):** `ver_non_input_consensus` cache short-circuit
  (tx_verification_utils.cpp:476) trusts `nic_verified_hf_version`. The producers of `pool_supplement`
  (fluffy-block assembly in `cryptonote_protocol`) are outside this subdir; the "set to 0 if unverified"
  contract (tx_verification_utils.h:96-97) is the load-bearing assumption.
- **OQ-3 (matches breadth §10):** verID verify-cache reuse across reorgs — guarded by the `untested_tx`
  assert (tx_verification_utils.cpp:340) and the `make_input_verification_id` binding of txhash⊕mixRing.
  Soundness depends on `valid_input_verification_id` being reset when the effective ring changes; the
  reorg-time reset of `txpool_tx_meta_t::valid_input_verification_id` should be cross-walked.
- **OQ-4 (matches breadth §10):** `kept_by_block` admission bypass (tx_pool.cpp:207-218, 235-258). The
  safety net is that such txs re-enter only via reorg apply (`switch_to_alternative_blockchain`
  blockchain.cpp:1147 → `handle_block_to_main_chain`), which re-runs full `check_tx_inputs`. No relay
  path promoting a kept_by_block tx to broadcast without re-validation was found in-component, but the
  relay state machine spans tx_pool + cryptonote_protocol.
- **No discrepancies** found between this independent trace and the breadth page's cited lines,
  severities, or reachability claims. The breadth page's `inflation/double_spend/chain_split = high/rare`
  labels are consistent with my trace: the counterfactual impact is high, but every in-component
  enforcing check is present and the residual cryptographic trust is delegated to `ringct`.

---

## D. Required accept-path symbol presence (coverage check)

`handle_block_to_main_chain`, `add_new_block`, `check_tx_inputs`, `check_tx_semantic`,
`validate_miner_transaction`, `have_tx_keyimg_as_spent`, `expand_transaction_2`, and the miner-tx
emission check (`validate_miner_transaction` reward cap + `prevalidate_miner_transaction`) are all
present above with file:line citations.

## E. Provenance
- Model: Claude Opus 4.8 (1M context). Second, independent cross-checking blind pass over the isolated
  source at pin 101e607139dd26e1b58006ac1d4b9c86b8c7c418.
- Files read for this annex: `blockchain.cpp` (have_tx_keyimg_as_spent, scan_outputkeys_for_indexes,
  prevalidate/validate_miner_transaction, check_tx_inputs both overloads, check_tx_input,
  expand_transaction_2, is_tx_spendtime_unlocked, handle_block_to_main_chain full accept loop,
  add_new_block), `cryptonote_core.cpp` (check_tx_semantic, keyimages_diff/ring_members/domain,
  add_new_tx, add_new_block, handle_incoming_tx region), `tx_verification_utils.cpp`
  (ver_input_proofs_rings, make_input_verification_id, ver_mixed_rct_semantics,
  ver_non_input_consensus + templated rule battery, rct-expand/verify helpers), `tx_pool.cpp`
  (add_tx, insert_key_images, have_tx_keyimges_as_spent). Cross-checked against the source-derived
  breadth page `out/components/cryptonote_core.md` (allowed input).
- Attestation: I did NOT read research artifacts (FINDINGS/audit/ideas/LOG/STATE/BLOCKERS/PLAN/TRIAGE/
  experiments/repro/gpt-5.5-retest/research papers, any *.tmp.md / gpt-* files). Derived entirely from
  source code and in-tree comments.
