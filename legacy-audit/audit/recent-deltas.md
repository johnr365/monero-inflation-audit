# recent-deltas.md - Lens E: what consensus code changed recently (audit the fresh code first)

Pinned commit `101e60713` (2026-06-05). Recon: Sonnet git-history sweep (Cycle 5), Opus-judged.
Premise: bugs cluster in recent deltas, not in crypto cores stable for years. Audit window =
since **HF15 (Bulletproofs+), ~2022-07-01** through the pin.

## HF timeline (mainnet, from `hardforks.cpp`)
- HF13 (CLSAG) ~2020-08-23; HF14 +1 day.
- **HF15 (BP+, view tags) ~2022-07-01; HF16 ~immediately after.** Current tip = HF16.
- New txs at tip route to **CLSAG + BP+ only**; legacy MLSAG/BP types reachable only for historical-block sync.

## Ranked recently-changed consensus code (most recent + most consensus-relevant first)
Sonnet-sourced (hashes/dates/subjects to re-verify); ranking is Opus.

| # | Hash | Date | Area | What changed | Audit-worthiness |
|---|------|------|------|--------------|------------------|
| 1 | `40eb82873` | 2026-01-02 | `tx_verification_utils.cpp`, `tx_pool.cpp`, `blockchain.cpp` | Replaced in-RAM ring-sig cache with DB-backed `input_verification_id` in `txpool_tx_meta_t`; renamed `ver_rct_non_semantics_simple_cached`->`ver_input_proofs_rings`. 823/307, 12 files. Docstring self-warns: "if this tx hash is stale, this function is not guaranteed to work." | **TOP. = H6/H8.** Caches ring-sig validity persistently; a stale/colliding ID = skipped ring-sig on a modified tx. |
| 2 | `2210f8518` | 2026-05-01 | `rctOps.cpp`, `rctSigs.cpp`, `rctTypes.h` | "ringct: make h2d fallible" - non-zero padding in pre-v10 long-amount commitment could pass proof-checking but fail receiver scan. | **= H9.** Freshest change in repo; amount-decode = inflation-adjacent. Is the failure propagated through ALL verRct callers? |
| 3 | `c069c04ed` | 2025-03-10 | `blockchain.cpp`, `tx_pool.cpp`, `cryptonote_core.cpp`, **NEW `tx_verification_utils.cpp`** | INTRODUCED `nic_verified_hf_version` + `ver_non_input_consensus` skip logic. 1169/1155, 25 files. Moved verification out of `blockchain.cpp`. | **= H8 core.** `if (nic_verified_hf_version==hf_version) return true` skips ALL non-input consensus (incl. the load-bearing KI subgroup check). Mis-routing = consensus bypass. |
| 4 | `3f964fcdb` | 2026-01-07 | `db_lmdb.cpp`, `blockchain.cpp` | New LMDB bulk `are_key_images_spent()` batch read path. | Double-spend correctness: batch path must match per-KI `have_key_image()` exactly. Off-by-one/ordering = double-spend reported unspent. |
| 5 | `0fc5e87f2` | 2025-10-09 | `blockchain.cpp::check_tx_inputs` | Removed a bulletproof count consensus rule. | **= H10.** Removing a consensus rule: verify no formerly-rejected BP tx is now admitted. |
| 6 | `ff4e86dc4` | 2025-01-18 | `rctSigs.cpp`, `rctTypes.h` | Removed unused range-proof types AND "fixed a serialization bug". | **= H10.** Serialization bug in RingCT = potential inflation; confirm the fix + that type removal left no reachable gap. |
| 7 | `51a72c120` | 2025-03-17 | `blockchain.cpp::check_tx_inputs` | Removed the pruned-tx skip guard. | **= H10.** Removing a safety skip; confirm no pruned tx reaches the path with the guard gone. |
| 8 | `292c05328` | 2025-10-06 | `blockchain.cpp`, `cryptonote_core.cpp` | "Cleaner validation" - rearranged accept/reject flow. | Small but on the accept/reject path; check reorder didn't drop a check. |
| 9 | `2eed71e57` | 2025-11-21 | `cryptonote_format_utils.cpp` | Fixed off-by-one in `add_extra_nonce_to_tx_extra()` length. | tx_extra length parsing -> node-disagreement/consensus-split potential. |
| 10 | `7159f92a5` | 2023-03-17 | NEW `tx_verification_utils.cpp` | "verRctNonSemanticsSimpleCached: fix fragility" - moved cache out of rctSigs; prior version was "fragile". | Understand what was fragile in the cache (H6 history). |
| 11 | `1a568deac` | 2022-12-20 | `rctSigs.cpp` | Original ring-sig result cache (8192 in-RAM). | H6 origin; cache-key collision/invalidation history. |
| 12 | `a0d80b1f9` | 2022-04-05 | `rctSigs.cpp`, `blockchain.cpp` | "plug bulletproofs plus into consensus" (HF15 wiring). | Baseline for BP+ consensus path (context for H3/H4). |

## Verification-caching machinery lifecycle (the hot zone - H6/H8)
1. `1a568deac` (2022-12) in-RAM cache of `verRctNonSemanticsSimple` (key = H(tx_hash, mixring)).
2. `7159f92a5` (2023-03) moved to NEW `tx_verification_utils.cpp`; introduced `ver_non_input_consensus`.
3. `c069c04ed` (2025-03) added `nic_verified_hf_version` + the skip `if(==hf_version) return true`. Reset `extra_block_txs.nic_verified_hf_version = 0` at `blockchain.cpp:2088`.
4. `40eb82873` (2026-01) DB-backed `make_input_verification_id` in `txpool_tx_meta_t`; offloaded cache bookkeeping to `Blockchain` callers.
5. `2c327aa32` (2026-05) spelling only.

Current skip (`tx_verification_utils.cpp` ~:472-489): `ver_non_input_consensus(pool_supplement& ps,...){ if (ps.nic_verified_hf_version==hf_version) return true; ... if (verified) ps.nic_verified_hf_version = hf_version; }`

## Opus re-ranking after recency (UPDATED Cycle 8)
1. ~~**H8 + H6 (verification-caching coverage)**~~ - **CLOSED Cycle 6 (high confidence).** Despite being the freshest/
   most-churned consensus code, the cache layer is soundly designed: two orthogonal caches each binding what its checks
   depend on. (a) `nic_verified_hf_version` set post-verify-only + HF-transition `validate()` backstop re-runs all NIC
   checks; (b)/(c) `make_input_verification_id` binds tx_hash + RESOLVED ring, recomputed live -> skip only on identical
   object; stale-hash is an internal-invariant guarded by the `version>2` reject. See ledger A8/A9, hypotheses H8/H6.
2. ~~**H9** (`2210f8518` h2d fallible)~~ - **CLOSED Cycle 7.** wallet-only; `h2d` 2 call sites both wallet decode;
   `ecdhInfo` never decoded by consensus; inflation protection commitment-based. Ledger A10.
3. ~~**H10** (removed rules `0fc5e87f2`, `ff4e86dc4`, `51a72c120`)~~ - **CLOSED Cycle 8.** all redundant / wallet-local /
   strictly-safer; no inflation regression at the pin. Ledger A11.
   - ~~`3f964fcdb` (row #4) bulk `are_key_images_spent()`~~ - **CLOSED Cycle 9 (H11).** The batch path
     (`has_key_images`, `db_lmdb.cpp`:3565) is RPC-only (`/is_key_image_spent`); the consensus double-spend gate
     (`check_tx_inputs`:3488 -> `have_tx_keyimg_as_spent` -> `has_key_image` :3548) is UNTOUCHED. Not consensus-
     reachable for double-spend. Ledger A12.
4. H3/H4/H5 (BP+ math single-vs-batch / M-padding / version-routing) - stable since HF15 wiring, not recently changed.
   **>> NEXT: Lens F** (BP+ transcript spec-vs-code differential against 2020/735) - now the top move; recent-delta
   vein is mined out.

**Lens E (recency) status: FULLY EXHAUSTED CLEAN.** Every consensus-relevant recent delta audited and closed sound:
rows 1/2/3/5/6/7 (H8/H6/H9/H10) + row 4 (H11, RPC-only). Only minor rows 8/9 (validation-flow rearrange `292c05328`,
tx_extra off-by-one `2eed71e57`) remain un-audited - both low-stakes for inflation (flow-reorder = no dropped check
found at H8; tx_extra length = node-disagreement/relay, not balance). Frontier moves off recency to the BP+ core.

## Top-5 audit-first sites (file:function)
1. `tx_verification_utils.cpp::ver_non_input_consensus(pool_supplement&,...)` ~:472-489 - the skip.
2. `tx_pool.cpp` add-to-pool with `nic_verified_hf_version` param (~:140-160) + callers in `blockchain.cpp` (~:700, ~:4105) passing the HF version on popped-block re-add.
3. `blockchain.cpp::check_tx_inputs` input-verification routing after `40eb82873` (`input_verification_id` correctness).
4. `rctSigs.cpp`/`rctOps.cpp` amount-decode after `2210f8518` (h2d failure propagation).
5. `db_lmdb.cpp::are_key_images_spent()` bulk path vs per-KI `have_key_image()`.
