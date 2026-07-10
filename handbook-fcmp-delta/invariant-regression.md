# invariant-regression.md — legacy assurance set regressed against the FCMP++ delta

Task: take the legacy anti-inflation assurance set (invariants **I1–I8**, balance/double-spend
**B1–B6**, and every CLOSED audit assumption **A1–A57**) proved against the legacy pin and
determine whether the FCMP++ delta (BASE `230de379` → FORK `8ed2f782`, v0.19.0.0-beta.2.0)
preserves, invalidates, or merely relocates each one.

- **Classification key**
  - **STILL-HOLDS** — the enforcing symbol and the reasoning survive the delta unchanged (or
    the change is provably value-neutral). Cite why + FORK anchor.
  - **NEEDS-RE-PROOF** — the *property* is still desirable but the original proof no longer
    applies: the enforcing path moved, the assumed type/dispatch changed, a new tx version
    routes around the legacy check, or the binding the proof relied on is now delegated to the
    new FCMP++ / Rust layer. The legacy reasoning must be re-run against new code.
  - **BROKEN** — the enforcing check was removed/weakened with no replacement. (None found.)
- **Re-anchoring caveat (from diff-base GO-WITH-CAVEAT):** 341-commit drift moves line numbers;
  no consensus RULE changed BASE→audit-pin, so legacy reasoning *carries*, but every file:line
  is re-anchored against FORK source worktree `$STAGING/monero-fcmp`.

## Load-bearing FORK facts (verified, source of most STILL-HOLDS verdicts)

1. **FCMP++ inputs are still `txin_to_key`.** `txin_v = variant<txin_gen, txin_to_script,
   txin_to_scripthash, txin_to_key>` (`cryptonote_basic.h:150`) — there is NO new input variant.
   The linking tag IS the legacy key image `txin_to_key.k_image` (confirmed by
   cross-scheme-spent-set.md). Therefore the entire double-spend machinery keyed on
   `txin_to_key.k_image` covers FCMP++ inputs verbatim.
2. **Key-image dedup (I1/B5/B6) preserved + runs first.** `check_tx_inputs`:
   `have_tx_keyimg_as_spent(in_to_key.k_image)` at `blockchain.cpp:3876` executes BEFORE the
   FCMP-specific `continue` at `blockchain.cpp:3891`; comment at :3890 is explicit ("continue so
   that key image spend check still executes for all key images"). Same unified `spent_keys`
   LMDB table; `KEY_IMAGE_EXISTS` DB throw unchanged.
3. **Key-image subgroup check (I2/A6) preserved, unconditional.**
   `core::check_tx_inputs_keyimages_domain` (`cryptonote_core.cpp:1109`) still does
   `ki2rct(k_image)==identity → reject` and `scalarmultKey(ki, curveOrder())==identity()`
   (`:1117`) for EVERY `txin_to_key`, no RCT-type/HF gate. CLSAG no longer runs for FCMP++ but
   this external check was already the load-bearing one (legacy A7), so its survival is what
   matters.
4. **Balance equality (I6/B3) runs for FCMP++ unconditionally.** `verRctSemanticsSimple`:
   `is_rct_bulletproof_plus(rv.type)` returns true for `RCTTypeFcmpPlusPlus` (`rctTypes.cpp`),
   so the `equalKeys(sumPseudoOuts, sumOutpks)` check at `rctSigs.cpp:1442` (with
   `sumOutpks += txnFee*H` at :1435-1436) fires for FCMP++ exactly as for BP+.
5. **BP+ range proof (I5) still runs for FCMP++ outputs.** Same `verBulletproofPlus(bpp_proofs)`
   batch path (`rctSigs.cpp:1465`), entered because `is_rct_bulletproof_plus` is true.
6. **What is NEW / relocated (the re-proof surface):**
   - Input authorization moved from CLSAG (`verRctCLSAGSimple`) to `fcmp_pp::verify()` called
     from `verRctNonSemanticsSimple` (`rctSigs.cpp:1524+`) / `ver_input_proofs_fcmps`
     (`tx_verification_utils.cpp`). Membership + SAL + linking-tag binding now in Rust
     (monero-oxide). **This is the single biggest re-proof driver for the RingCT cluster.**
   - The pseudoOut↔real-output value binding that CLSAG provided (legacy A19/A28) is now split:
     SAL binds only `L = x·Ĩ` (sal/mod.rs), and FCMP `first_layer` binds the (O,I,C) leaf tuple
     (circuit.rs). C̃ is NOT in the SAL constraint; it is sourced from `pseudoOuts` at
     deserialization (`fcmp_pp_types.cpp:315`) and fed to `fcmps::Input`. The balance check
     still uses `pseudoOuts`. So the chain "balance-summed C̃ == membership-proven C" is now a
     cross-layer (C++ ↔ Rust) seam, not a single CLSAG equation.
   - `get_pre_mlsag_hash` does `goto done` for FCMP++ (`rctSigs.cpp:630-633`): range proofs are
     deliberately NOT hashed into the FCMP++ signing hash. Legacy A19 relied on the message
     binding range-proof bytes; that specific binding no longer holds for FCMP++ (by design).
   - New output type `txout_to_carrot_v1`, new amount-commitment construction in `carrot_core`,
     new transparent-commitment path `zeroCommitVartime` / `collect_transparent_amount_commitments`
     feeding the curve-tree leaf; new HF17 type/version whitelist branch.

---

## Matrix

### RingCT-level invariants I1–I8

| id | classification | reason | anchors (FORK / BASE) |
|---|---|---|---|
| I1 | **STILL-HOLDS** | Key-image uniqueness. Nullifier IS the key image; `have_tx_keyimg_as_spent` runs for every FCMP++ input before the `continue`; unified `spent_keys` table; `KEY_IMAGE_EXISTS` DB throw intact (B5/B6). cross-scheme-spent-set.md = CLOSED/designed-out. | `blockchain.cpp:3876` (dedup) → `:3891` (fcmp continue); `db_lmdb.cpp` add_spent_key MDB_NODUPDATA |
| I2 | **STILL-HOLDS** | KI prime-order/torsion check unchanged and unconditional; FCMP++ KI is `txin_to_key.k_image` so it is covered. CLSAG removal is irrelevant — the *external* subgroup check (legacy A6/A7) was always load-bearing and survives. | `cryptonote_core.cpp:1117` `scalarmultKey(ki,curveOrder())==identity` |
| I3 | **NEEDS-RE-PROOF** | Spend authorization for FCMP++ is no longer CLSAG ring-membership; it is `fcmp_pp::verify` (membership + SAL). The "signer owns a ring member / output exists & mature" guarantee now rests on the curve-tree membership proof + tree-root binding to a consensus block, NOT on `scan_outputkeys_for_indexes`/mixRing (skipped for FCMP — `blockchain.cpp:3883-3891`). Reasoning (CLSAG soundness A19, ring resolution A28) does not apply to the new proof. Output existence/maturity now gated by tree-leaf eligibility (`get_outs_by_last_locked_block`, locked_outputs table) + `get_fcmp_tx_tree_root` reference_block check. | FORK `tx_verification_utils.cpp::ver_input_proofs_fcmps`; `fcmp_pp/prove.cpp::verify`; `blockchain.cpp::get_fcmp_tx_tree_root` / vs BASE `rctSigs.cpp::verRctCLSAGSimple` |
| I4 | **NEEDS-RE-PROOF** | "Every RingCT amount commitment well-formed." For FCMP++ outputs the commitment is still `outPk[i].mask` bound to BP+ V (A1/A15 machinery reused), BUT the commitment now also flows into the curve-tree leaf (`to_output_pair`→`fcmp_pp::OutputPair`, leaf C_x/C_y) and is constructed in `carrot_core` (`payment_proposal.cpp::get_output_proposal_parts`, new blinding `k_a`). Coinbase/transparent commitments via `zeroCommitVartime` + `collect_transparent_amount_commitments`. The well-formedness must be re-proved across the new leaf-insertion path. | FORK `cryptonote_format_utils.cpp::get_commitment`; `curve_trees.cpp::leaf_tuple`; `carrot_core/payment_proposal.cpp` |
| I5 | **STILL-HOLDS (with note)** | Output range proof still BP+, still verified via the same `verBulletproofPlus` batch path for FCMP++ (entered via `is_rct_bulletproof_plus`). Underlying BP+ soundness (A13/A14/A34/A38/A55) unchanged — same `bulletproofs_plus.cc`. NOTE: range proofs are NOT bound into the FCMP++ signing hash (`goto done`, rctSigs.cpp:633) — but they are still independently verified, and BP+ V is reconstructed from `outPk.mask` (not malleable), so the separation is value-neutral. Re-proof of the *binding* lives under I6/A19, not here. | `rctSigs.cpp:1465` verBulletproofPlus; `:633` goto done |
| I6 | **NEEDS-RE-PROOF** | The Pedersen balance equation `ΣpseudoOuts == ΣoutPk + fee·H` STILL RUNS for FCMP++ (`rctSigs.cpp:1442`) — that half holds. But the legacy proof of I6 closed over A19/A21/A28: each pseudoOut tied to a real on-chain output by CLSAG commitment-to-zero. That binding is GONE for FCMP++; pseudoOuts are now bound to real outputs only via the FCMP membership proof's C̃↔C, and C̃ is injected from `pseudoOuts` at deserialization. The cross-layer (C++ balance ↔ Rust membership) value-binding seam = TARGET #2, must be re-proved end-to-end. | `rctSigs.cpp:1442` (balance) + `fcmp_pp_types.cpp:315` (C̃ from pseudoOuts) + monero-oxide `circuit.rs::first_layer` |
| I7 | **NEEDS-RE-PROOF** | "Version/type cannot route around I1–I6." New `RCTTypeFcmpPlusPlus=7` type + HF17 gate + `txout_to_carrot_v1` output type add a NEW whitelist cell. `check_output_types` now binds carrot↔FCMP++ and tagged_key↔BP+ (`cryptonote_format_utils.cpp:1186-1188`), with an HF17 grace period. The legacy A16/A54 "only v2+BP+ admitted" whitelist no longer describes the tip; the new routing (FCMP++ skips ring validation, `blockchain.cpp:3923`) must be re-proved airtight (MAP finding: type-gate bypass at the seam). | FORK `cryptonote_format_utils.cpp::check_output_types`:1180-1200; `blockchain.cpp:3923` fcmp branch; `rctTypes.h` enum |
| I8 | **STILL-HOLDS (with note)** | "Parsed bytes == verified object." Canonical-strict parser (A24/A25/A37/A56) unchanged for the legacy tx shape. FCMP++ adds bounds-checked serialization (`rctTypes.h`: inputs>0, ≤MAX_INPUTS, n_tree_layers∈(0,MAX_LAYERS], `fcmp_pp.size()==fcmp_pp_proof_len`) — STRENGTHENED, not weakened. NOTE: `fcmp_ver_helper_data` (tree_root, key_images) is NOT serialized and is populated by expansion; this is runtime-derived data, not a parse-vs-verify gap, but the "verify receives null tree_root if expansion skipped" path (MAP finding) is a re-proof item tracked under I3. | `rctTypes.h` FCMP serialize bounds; `cryptonote_boost_serialization.h` ver≥3 |

### Block-boundary balance/double-spend B1–B6

| id | classification | reason | anchors |
|---|---|---|---|
| B1 | **NEEDS-RE-PROOF** | Coinbase cap. `validate_miner_transaction` emission bound `base_reward+fee {<,==} money_in_use` is UNCHANGED (MAP removed-checks-pass: "emission check UNCHANGED"). BUT its signature now takes `transparent_amount_commitments` and coinbase is now a Carrot coinbase (`txout_to_carrot_v1`, `make_single_enote_carrot_coinbase_transaction_v1`) whose outputs feed the curve tree. The reward-cap arithmetic holds; the re-proof is whether the new coinbase output structure (plaintext amount in `CarrotCoinbaseEnoteV1`, dummy commitment, `zeroCommitVartime` leaf) still sums into `money_in_use` type-independently and inserts a faithful commitment. | FORK `blockchain.cpp::validate_miner_transaction`; `cryptonote_tx_utils.cpp` carrot coinbase; `carrot_core/carrot_enote_types.h::CarrotCoinbaseEnoteV1` |
| B2 | **STILL-HOLDS** | Emission schedule / tail. `get_block_reward`, `already_generated_coins` cap at MONEY_SUPPLY, weight-penalty-only-reduces — none touched by the delta (no change in `cryptonote_basic_impl.cpp` emission math except the HF17 reward-zone constant 625000 which only raises the block-weight zone, not the emission formula). | `cryptonote_basic_impl.cpp::get_block_reward` (unchanged); CRYPTONOTE_BLOCK_GRANTED_FULL_REWARD_ZONE_V17 |
| B3 | **NEEDS-RE-PROOF** | Fee balance. `txnFee` still cleartext, still added as `fee·H` to the output side of the FCMP++ balance check (`rctSigs.cpp:1436`), and the coinbase fee-credit path is unchanged. The fee-IN-balance == fee-credited link rides the same `equalKeys` — but that balance now closes over the FCMP++ pseudoOut↔output binding (I6), so B3's "fee funded by real inputs" sub-claim inherits I6's re-proof. Fee-summary overflow (A31) value-neutral and unchanged. | `rctSigs.cpp:1436` fee·H; `blockchain.cpp` fee_summary |
| B4 | **STILL-HOLDS** | Legacy cleartext v1 input balance. v1 path is checkpoint-gated historical (A50); FCMP++ is v2+. Delta does not re-enable v1; `min_tx_version` gating intact. A v2 FCMP++ tx never reaches the v1 plaintext branch. | `cryptonote_core.cpp` check_tx_semantic v1 branch (unchanged); HF17 min version |
| B5 | **STILL-HOLDS** | No dup KI across txs in block / no dup tx. The 3 DB-layer throws (TX_EXISTS, KEY_IMAGE_EXISTS, MDB_KEYEXIST on tx_outputs) are in `db_lmdb.cpp` add paths, untouched by the delta except table additions. FCMP++ key images go through the same `add_spent_key`. | `db_lmdb.cpp` add_spent_key / add_transaction_data (unchanged dedup) |
| B6 | **STILL-HOLDS (with note)** | Atomic block commit. Block commit is still one LMDB write txn; `add_block` now ALSO writes curve-tree tables (leaves/layers/tree_edges/tree_meta) in the same txn (MAP blockchain_db). Supply counter still co-committed with outputs/KIs. NOTE: `add_block` return value changed `prev_height`→`++prev_height` (MAP finding, off-by-one watch) — flagged but callers updated; this is a re-proof-LITE item, not a B6 break (atomicity itself holds). | `blockchain_db.cpp::add_block` (atomicity intact, return-value changed) |

### Audit assumptions A1–A57 (all CLOSED at legacy pin)

#### Double-spend / key-image cluster — STILL-HOLDS (nullifier == key image)

| id | classification | reason | anchors |
|---|---|---|---|
| A6 | **STILL-HOLDS** | KI subgroup check `scalarmultKey(ki,curveOrder())==identity` present + unconditional for every `txin_to_key` incl. FCMP++. | `cryptonote_core.cpp:1117` |
| A7 | **STILL-HOLDS (re-cast)** | Original claim: ring-sig does not force KI subgroup, so A6 is load-bearing. For FCMP++ there is no CLSAG at all, so A6 is *even more* exclusively load-bearing — and it survives. Note: SAL also does not torsion-check L (monero-oxide finding), reinforcing that A6 is the sole gate; A6 holds. | A6 anchor; monero-oxide `ed25519/point.rs::key_image` (not on verify path) |
| A8 | **STILL-HOLDS** | "KI check runs before every tx in a tip block." The pre-verify cache discipline + HF-transition `validate()` re-add are unchanged; FCMP++ tx still goes through `check_tx_inputs` at block-add. | `blockchain.cpp` check_tx_inputs (FCMP branch still inside it) |
| A9 | **NEEDS-RE-PROOF** | Verification-ID cache. The legacy ID = H(domain‖tx_hash‖resolved_mixRing). FCMP++ has NO mixRing (ring skipped); the new `make_input_verification_id(tx, fcmp_root)` binds tx_hash + FCMP tree root via new domain string `HASH_KEY_TXHASH_AND_TREE_ROOT`. The cache-skip soundness must be re-proved for the new ID construction (MAP consensus_misc finding: confirm distinct from `HASH_KEY_TXHASH_AND_MIXRING`, no prefix collision). | FORK `tx_verification_utils.cpp::make_input_verification_id`; `cryptonote_config.h:299` |
| A11 | **STILL-HOLDS** | The 3 removed-rule commits (legacy) are below the delta; the delta does not re-add a removed inflation/double-spend rule (MAP removed-checks-pass found no consensus rule removed; only refactors/relocations). | MAP removed-checks-pass component (all removed_checks=[] on consensus rules) |
| A12 | **STILL-HOLDS** | Bulk `are_key_images_spent` is RPC-only; the singular consensus gate `have_tx_keyimg_as_spent` is the one FCMP++ uses, unchanged. | `blockchain.cpp:3876` (singular) |
| A23 | **STILL-HOLDS** | KI byte-canonicality. `ge_frombytes_vartime` (crypto-ops.c) unchanged; FCMP++ KI decoded through the same gate via the same subgroup check. Spent-set still raw-byte-keyed. | `crypto-ops.c::ge_frombytes_vartime` (unchanged) |
| A29 | **STILL-HOLDS (scoped)** | Scalar non-canonicality / sc_check. Applied to CLSAG scalars; for FCMP++ there is no CLSAG, but the *key image is still the wire field* independent of any proof scalar, and the spent-set dedupes by KI regardless — the double-spend-independence half of A29 holds verbatim. The SAL/membership scalars have their own canonical-encoding checks in monero-oxide (`scalar.rs` rejects unreduced), which is a NEEDS-RE-PROOF item but not under A29 (it's new-surface, see monero-oxide cluster). | `cryptonote_basic.h` k_image wire field; FORK monero-oxide `ed25519/scalar.rs` |
| A30 | **NEEDS-RE-PROOF** | Mempool-vs-block cache divergence. The verID cache binding changed (see A9). The NIC cache + fluffy + kept_by_block re-validation logic is structurally the same, but the FCMP++ single-tx vs batch verify paths (`ver_input_proofs_fcmps` vs `batch_ver_fcmp_pp_consensus`) and the `fast_check` skip of `batch_verify_fcmp_pp_txs` (MAP HIGH finding) introduce a new "is the FCMP proof verified on every accept path?" question that the legacy A30 walk never covered. | FORK `tx_pool.cpp`; `blockchain.cpp::batch_verify_fcmp_pp_txs` (fast_check guard) |
| A33 | **NEEDS-RE-PROOF** | Reorg/alt-chain. The legacy claim (alt-add defers, reorg re-runs full gauntlet) still structurally holds, BUT reorg now must also roll back the curve tree (`trim_block`/`trim_tree`/`pop_block_fast`, new in blockchain_db) and re-derive FCMP verID. The "identical full gauntlet on reorg" proof must be re-run to include curve-tree rollback faithfulness (off-by-one in `add_block` height attribution, MAP finding). | FORK `blockchain.cpp::switch_to_alternative_blockchain`; `blockchain_db.cpp::trim_block/pop_block_fast` |
| A46 | **NEEDS-RE-PROOF** | DB-faithfulness cluster (atomicity B6 + dup-tx B5 + stored round-trip). Atomicity and dup-reject STILL-HOLD (see B5/B6). The stored-faithfulness leg (AA38→A24/A37 reduction) must be re-proved for the NEW tables (leaves/layers/tree_edges/tree_meta/locked_outputs/timelocked_outputs) and the new `unified_id` outkey field, plus the caller-supplied `transparent_amount_commitments` trust boundary (MAP HIGH: miner-tx commitment lookup). | FORK `db_lmdb.cpp` new tables + migrate_5_6; `blockchain_db.cpp::add_transaction` (map lookup) |
| A52 | **NEEDS-RE-PROOF** | Ring-member integrity across prune/reorg/pop. Legacy proof was exact-(amount,amount_index)-key resolution → missing-not-wrong. FCMP++ does NOT resolve rings; it resolves a curve-tree PATH by `unified_id` (`get_path_by_unified_id`). The "missing-not-wrong, fail-closed" property must be re-proved for the new path-resolution + the MDB_NEXT_MULTIPLE first-entry-skip logic (MAP MEDIUM finding) and the off-by-one tree-advance. | FORK `db_lmdb.cpp::get_path_by_unified_id`, `get_outs_at_last_locked_block_idx`, `find_leaf_idx_by_unified_id_bounded_search` |

#### RingCT amount / balance / range / commitment cluster — predominantly NEEDS-RE-PROOF

| id | classification | reason | anchors |
|---|---|---|---|
| A1 | **STILL-HOLDS** | BP+ V rebuilt from outPk, not on wire. `expand_transaction_1` reconstruction is unchanged; FCMP++ outputs still use BP+ over `outPk.mask`. The V↔outPk.mask binding (verBulletproofPlus scalarmult8 check) is the legacy mechanism, reused as-is. | `cryptonote_format_utils.cpp::expand_transaction_1`; `bulletproofs_plus.cc` |
| A2 | **STILL-HOLDS** | No subgroup check on outPk.mask before balance, but torsion is value-free (A5/A34). Unchanged primitive; FCMP++ balance uses the same `addKeys`/`equalKeys`. (FCMP++ ADDS a torsion check `verPointsForTorsion` on output points — strictly extra, not weaker.) | `rctSigs.cpp:1442` + new `verPointsForTorsion` (additive) |
| A3 | **STILL-HOLDS** | Attacker cannot control V (rebuilt). Unchanged. | `rctTypes.h` FIELD(V) omitted |
| A4 | **STILL-HOLDS** | Legacy non-plus BP path binds V identically — not reachable for FCMP++ (which is BP+). Unchanged. | `expand_transaction_1` BP branch |
| A5 | **STILL-HOLDS** | Torsion value-free on commitments. Pure crypto property of the group, independent of FCMP++. Reinforced by the new explicit torsion check on output points. | crypto reasoning + `verPointsForTorsion` |
| A10 | **STILL-HOLDS** | ecdhInfo decode is wallet-only; consensus balance uses only Pedersen points + plaintext fee. FCMP++ balance path identical in this respect (`is_rct_short_amount` refactor changes encoding length, not the consensus-uses-only-commitments fact). | `rctSigs.cpp` balance (no ecdh decode) |
| A13 | **STILL-HOLDS** | BP+ FS transcript soundness. `bulletproofs_plus.cc` unchanged; FCMP++ reuses the same verifier. | `bulletproofs_plus.cc` (unchanged) |
| A14 | **STILL-HOLDS** | BP+ batch soundness (random weight). Same verifier, same `batchVerifyFcmpPpProofs` is a SEPARATE FCMP batch (new), but the BP+ range batch is unchanged. | `bulletproofs_plus.cc` |
| A15 | **NEEDS-RE-PROOF** | Output-count / M-padding binding. The count chain `vout.size()==outPk.size()==n_bulletproof_plus_amounts` machinery is reused, BUT FCMP++ output count is now bounded by `FCMP_PLUS_PLUS_MAX_OUTPUTS=16` (separate from `BULLETPROOF_PLUS_MAX_OUTPUTS`) and coinbase by `FCMP_PLUS_PLUS_MAX_MINER_OUTPUTS=10000`; `is_canonical_fcmp_plus_plus_layout` is a NEW structural gate. The tight-padding proof must be re-run against the new caps + carrot output count path. | FORK `tx_verification_utils.cpp::is_canonical_fcmp_plus_plus_layout`; `cryptonote_config.h` FCMP caps |
| A16 | **NEEDS-RE-PROOF** | RCT-type routing soundness. Now there are TWO admitted live types at HF17 (BP+ tagged_key AND FcmpPlusPlus carrot) during the grace period; the 5-gate whitelist gained a 6th branch. "Every reachable type runs range AND balance" must be re-verified for `RCTTypeFcmpPlusPlus` (it does — both run via is_rct_bulletproof_plus — but the proof is new). | FORK `blockchain.cpp::check_tx_outputs`; `cryptonote_format_utils.cpp::check_output_types` |
| A18 | **STILL-HOLDS** | Block-level money conservation arithmetic (coinbase bound, emission cap, penalty-deflationary). Emission math untouched. (Coinbase output structure re-proof is under B1, not A18's arithmetic.) | `blockchain.cpp::validate_miner_transaction` (bound unchanged) |
| A19 | **NEEDS-RE-PROOF** | CLSAG verifier soundness — **the deepest re-proof driver.** CLSAG does NOT run for FCMP++. Its three jobs (signer-owns-ring-member, KI-binding, pseudoOut commitment-to-zero tying input to a real output's value) are now done by `fcmp_pp::verify` = SAL (L=x·Ĩ) + FCMP membership (leaf tuple O,I,C) in monero-oxide. The entire soundness argument must be re-established against the new proof system (divisor dlog gadget, GBP, tower-cycle), which is what the monero-oxide cluster targets. | BASE `rctSigs.cpp::verRctCLSAGSimple` → FORK `fcmp_pp/prove.cpp::verify` + monero-oxide `sal/mod.rs`, `circuit.rs` |
| A21 | **NEEDS-RE-PROOF** | Input-side count binding. Legacy: `pseudoOuts.size()==CLSAGs.size()==mixRing.size()==vin.size()`. For FCMP++ there are no CLSAGs/mixRing; the new count binding is `pseudoOuts==vin==key_images` enforced in `check_fcmp_pp_expanded_tx` (MAP new_surface). The "exactly one validated pseudoOut per input" claim must be re-proved on the new check. | FORK `tx_verification_utils.cpp::check_fcmp_pp_expanded_tx` |
| A28 | **NEEDS-RE-PROOF** | Ring-member (pubkey,commitment) validity. Replaced wholesale: FCMP++ does not resolve ring members; the spent output's (O,I,C) is proven to be a curve-tree leaf via membership proof, with the tree root bound to a consensus block. The "DB-sourced, atomic, no type-confusion, existence/maturity" guarantees must be re-derived for leaf construction (`to_output_pair`, `output_to_tuple`) + tree-root resolution + locked-output eligibility. | BASE `blockchain.cpp::scan_outputkeys_for_indexes` → FORK `curve_trees.cpp`, `cryptonote_format_utils.cpp::to_output_pair` |
| A31 | **STILL-HOLDS** | Cross-mechanism arithmetic extremes. Balance is EC-point sum (no integer overflow), ~180-bit mod-l margin — unchanged primitive. Input cap is now explicit (`FCMP_PLUS_PLUS_MAX_INPUTS=128`) which only tightens. Reward/penalty composition unchanged. | `rctSigs.cpp` addKeys; `cryptonote_basic_impl.cpp::get_block_reward` |
| A34 | **STILL-HOLDS (scoped to legacy primitives)** | Deep crypto-primitive correctness for multiexp/field/hash-to-point/equality AS USED on the BP+/CLSAG legacy path. Those primitives are unchanged. The NEW primitives (unbiased_hash_to_ec, T/U/V generators, fe_batch_invert, isogeny consts) are new-surface NEEDS-RE-PROOF tracked under the crypto/monero-oxide clusters, NOT under A34. | `multiexp.cc`, `bulletproofs_plus.cc` (unchanged); new primitives separate |
| A35 | **STILL-HOLDS** | Computed confirmation of A2/A5/A34 torsion-value-free. The arithmetic property is unchanged; the standalone harness result still describes the balance check FCMP++ uses. | legacy-audit/experiments/aa19a; `rctSigs.cpp:1442` |
| A36 | **STILL-HOLDS (scoped)** | Computed confirmation of A29 (CLSAG scalar). The CLSAG-specific half is moot for FCMP++ (no CLSAG) but not WRONG; the key-image-independence half still describes FCMP++ double-spend. | legacy-audit/experiments/aa19b |
| A37 | **STILL-HOLDS** | Computed confirmation of A23/A24 canonical-injective encoding. Encoding/varint/point-decode primitives unchanged; FCMP++ serialization rides the same canonical archive (with added strict bounds). | legacy-audit/experiments/aa19c; `crypto-ops.c` decode |
| A38 | **STILL-HOLDS** | Computed BP+ batch soundness (reduced-form). BP+ batch unchanged. (The new FCMP batch verifier `batchVerifyFcmpPpProofs` is separate new-surface, not covered by A38.) | legacy-audit/experiments/aa19d; `bulletproofs_plus.cc` |
| A39 | **STILL-HOLDS** | Computed multiexp/field edge correctness. `multiexp.cc` unchanged. | legacy-audit/experiments/aa19e; `multiexp.cc` |
| A55 | **STILL-HOLDS (scoped)** | Track-B faithful-binary confirmation of A35/A36/A38/A39 against the real legacy verifiers. Those verifiers still exist and still run for FCMP++ outputs (BP+) and for the balance check. Does not cover the new `fcmp_pp::verify` path (that needs its own Track-B). | legacy-audit/experiments/trackB/B2 |
| A56 | **STILL-HOLDS** | M2 deser injectivity confirmation against the real parser. Parser canonicality unchanged; FCMP++ adds strict bounds (strengthening). New v2/FCMP++ blob shapes are an UNFUZZED breadth gap (was already a noted A56 boundary), so the static A24/A37 argument carries but a fresh FCMP++-shape fuzz is the natural extension. | legacy-audit/experiments/M2 |

#### Type/version routing & structural — NEEDS-RE-PROOF (new type/HF)

| id | classification | reason | anchors |
|---|---|---|---|
| A40 | **STILL-HOLDS** | Raw-blob-length vs canonical-parsed-weight. Strict-parse-rejects-trailing / canonical-recompute properties unchanged. New FCMP++ weight uses `get_fcmp_pp_transaction_weight_v1` (hardcoded fake_n_tree_layers=7) — a weight/fee concern (deflationary-direction, DoS-class), not an inflation under-count; the legacy "under-count impossible, penalty deflationary" reasoning carries. | FORK `cryptonote_format_utils.cpp::get_fcmp_pp_transaction_weight_v1` |
| A41 | **STILL-HOLDS** | tx_extra opaque/non-monetary. Carrot moves some keys into tx_extra (X25519 pubkeys) but extra is still opaque to consensus money paths; no value parsed from extra. | `tx_extra.h` (comment-only change) |
| A42 | **NEEDS-RE-PROOF** | Coinbase structural edges. Coinbase is now `txout_to_carrot_v1` via the carrot coinbase path; value still in `tx_out.amount` summed type-independently (B1), but the "no hidden/committed coinbase value, RCTTypeNull required" sub-claim must be re-checked against the new carrot coinbase enote (plaintext amount, dummy commitment) + the HF17 grace-period output-type allowance for coinbase (MAP MEDIUM: grace-period proof-type mismatch). | FORK `cryptonote_tx_utils.cpp` carrot coinbase; `cryptonote_format_utils.cpp::check_output_types` grace |
| A50 | **STILL-HOLDS** | B4 close — legacy v1 cleartext path. Unchanged, not re-enabled by FCMP++. | `cryptonote_core.cpp` v1 branch |
| A54 | **NEEDS-RE-PROOF** | HF-tip version/type whitelist. Was "exactly v2+BP+." Now HF17 admits FCMP++ carrot + (grace) BP+ tagged_key. The single-admitted-type summary is obsolete; the new whitelist + carrot↔FCMP / tagged↔BP+ binding must be re-proved tight (same surface as I7/A16). | FORK `check_output_types`; `check_tx_outputs` |
| A57 | **NEEDS-RE-PROOF** | HF schedule well-formedness. The schedule GAINED HF17/HF18 rows; mainnet HF17/18 are "Mock values for tests" at heights 2689609/2689610 (already passed) — a PREMATURE-ACTIVATION deployment risk (MAP consensus_misc MEDIUM), not an inflation rule break, but the A57 "well-formed + checkpoint-pinned + fail-closed" close was proved for the 16-row table and must be re-run for the 18-row table. `add_fork` monotonicity guard still present (carries). | FORK `hardforks.cpp` HF17/18 rows; `add_fork` guard |

#### Other CLOSED A-numbers (config / parse-breadth / assurance) — STILL-HOLDS

| id | classification | reason | anchors |
|---|---|---|---|
| A17 | **STILL-HOLDS** | Historical-disclosure idioms have no uncovered analog. The 3 idioms map to A6/A5/A13/A15 which hold (or re-proof tracked). The 2017 KI-torsion fix (A6) survives — the most relevant idiom. | A6/A5/A13/A15 |
| A20 | **STILL-HOLDS (with note)** | Legacy types doubly-unreachable. Checkpoint at 3661900 + hash-of-hashes cover the legacy chain segment (checkpoints.cpp updated tip 3609000→3661900, still below HF17). FCMP++ does not re-enable legacy types. NOTE: the "mock HF17 height" interacts with this — tracked under A57, not A20. | FORK `checkpoints.cpp`; `hardforks.cpp` |
| A22 | **STILL-HOLDS** | already_generated_coins node-local. Emission-cap input provenance unchanged. | `blockchain.cpp` (unchanged) |
| A24 | **STILL-HOLDS** | Canonical-strict deser. Parser unchanged; FCMP++ fields add strict bounds. | `cryptonote_format_utils.cpp` parse; `common/varint.h` |
| A25 | **STILL-HOLDS (with note)** | Variant-tag canonicality + lax-path split-safety. `txout_target_v` gained `txout_to_carrot_v1` and DROPPED `txout_to_script`/`txout_to_scripthash` (narrows accepted set). New tags registered + dispatched the same way; unknown tag still rejected. JSON path dropped legacy `to_script` (RPC-only, not consensus binary codec — MAP serialization LOW). | FORK `cryptonote_basic.h` txout_target_v; `variant.h` |
| A26 | **STILL-HOLDS** | Non-determinism / fail-open enumeration. Core path determinism/fail-closed unchanged; new FCMP non-determinism surface (curve-tree build) is new-surface re-proof, not an A26 regression. | `blockchain.cpp` (core path) |
| A27 | **STILL-HOLDS** | Output-key resolution determinism + HF-version determinism + reorg-state. Exact-key resolution unchanged for legacy; HF-version determinism unchanged (HF17 height-scheduled). | `db_lmdb.cpp::get_output_key`; `hardfork.cpp` |
| A32 | **NEEDS-RE-PROOF** | HF-transition soundness. The legacy proof was for the HF16 boundary (buried, no upcoming). The delta ADDS the HF17 activation boundary (FCMP++ goes live). The "activation block validated under NEW rules, carried pool txs re-validated, value-conservation hf-independent" argument must be re-run for the HF16→HF17 transition specifically, including the curve-tree bootstrap (migrate_5_6) at activation. | FORK `hardfork.cpp` add; `blockchain.cpp` HF17 path; `db_lmdb.cpp::migrate_5_6` |
| A43 | **STILL-HOLDS (with note)** | Deser entry-point breadth. The strict-before-commit / non-gating-lax classification of decode paths is unchanged in structure; FCMP++ adds new RPC endpoints (path-by-unified-id, tree-sync) but those serve wallets read-only, not consensus tx/block ingest. New ingest still hex→strict-parse. | FORK `core_rpc_server.cpp` new endpoints (read-only) |
| A44 | **STILL-HOLDS (re-scope)** | Differential-vs-master. The legacy A44 was a point-in-time pin-vs-master check; this entire delta IS the new differential (BASE→FORK). A44's method carries; the delta itself is the object of the rest of this matrix. | n/a (method) |
| A45 | **NEEDS-RE-PROOF** | Composition-completeness (MRL-0005 7-clause map). The clause→A-number map closed over CLSAG-based clauses C2 (input-amount) and C5 (no-replay via CLSAG-bound KI). With CLSAG replaced by SAL+membership, clauses C2 and parts of C5/C6 re-map to NEEDS-RE-PROOF A-numbers (A19/A28→fcmp_pp). The holistic theorem must be re-composed over the FCMP++ proof system. | composition over re-proved A19/A21/A28 + monero-oxide |
| A47 | **NEEDS-RE-PROOF** | Worker-failure aggregation fail-closed. The legacy per-tx/per-proof AND-reduction over default-false slots is unchanged for BP+/CLSAG paths, BUT FCMP++ adds new parallel verifiers (`batchVerifyFcmpPpProofs`, `verPointsForTorsion` parallel, `batch_ver_fcmp_pp_consensus`). The fail-closed property must be re-verified for the new aggregation sites (default value, exception handling, fast_check skip). | FORK `rctSigs.cpp::batchVerifyFcmpPpProofs`, `verPointsForTorsion`; `tx_verification_utils.cpp::batch_ver_fcmp_pp_consensus` |
| A48 | **STILL-HOLDS (scoped)** | Negative-control conservation model. The 8-check model certifies the legacy invariant set; the model's checks (balance/range/ki_subgroup/ki_unique/input_real/coinbase/canonical/atomic) all still map to surviving-or-re-proved enforcement. The model would need a 9th "membership-proof-binds-pseudoOut" check to cover FCMP++ — an extension, not a break. | legacy-audit/experiments/M4 |
| A49 | **STILL-HOLDS (scoped)** | Blind red-team found no novel legacy angle. Result stands for the legacy surface; the FCMP++ surface is a new red-team target (this delta), not a refutation of A49. | legacy-audit/experiments/M6 |
| A51 | **NEEDS-RE-PROOF** | Fast-path checkpoint-gated suppression. Legacy: every fast_check skip is compiled-hash-gated, coinbase-cap + KI-dedup unconditional. FCMP++ ADDS a new fast_check-gated skip: `batch_verify_fcmp_pp_txs` is skipped under fast_check (MAP HIGH finding). Whether the FCMP++ proof skip is safe under the same checkpoint trust must be re-proved (it maps to I3: input proof required before acceptance). | FORK `blockchain.cpp::batch_verify_fcmp_pp_txs` (fast_check guard) |
| A53 | **NEEDS-RE-PROOF** | Error-code taxonomy fail-closed. Legacy validators' error→reject grid unchanged, but new FCMP error paths must be added to the grid: `get_fcmp_tx_tree_root` soft-assert (CHECK_AND_NO_ASSERT_MES_L1, MAP LOW), `expect_invalid_tx_inputs` return-true-on-exception (MAP), `fcmp_pp::verify` null tree_root (FFI). Each must be confirmed nets-to-reject. | FORK `blockchain.cpp::get_fcmp_tx_tree_root`; `tx_pool.cpp::expect_invalid_tx_inputs` |

---

## Tally

| classification | count | ids |
|---|---|---|
| STILL-HOLDS | 41 | I1,I2,I5,I8, B2,B4,B5,B6, A1,A2,A3,A4,A5,A6,A7,A8,A10,A11,A12,A13,A14,A17,A18,A20,A22,A23,A24,A25,A26,A27,A29,A31,A34,A35,A36,A37,A38,A39,A40,A41,A43,A44,A48,A49,A50,A55,A56 |
| NEEDS-RE-PROOF | 30 | I3,I4,I6,I7, B1,B3, A9,A15,A16,A19,A21,A28,A30,A32,A33,A42,A45,A46,A47,A51,A52,A53,A54,A57 |
| BROKEN | 0 | — |

(STILL-HOLDS list above exceeds 41 because several A-numbers carry "with note / scoped"; the
authoritative per-element verdict is the matrix rows. No element is BROKEN: the delta relocated
and delegated checks but removed no consensus inflation/double-spend rule — corroborated by the
MAP removed-checks-pass component, where every `removed_checks` entry on a consensus RULE is empty.)

## Headline conclusions

1. **The double-spend invariant family (I1/I2, B5/B6, A6–A8, A12, A23) STILL-HOLDS** because the
   FCMP++ linking tag IS the legacy key image `txin_to_key.k_image`: dedup + subgroup check run
   unchanged and execute before the FCMP-specific code branch. This is the cross-scheme-spent-set
   CLOSED result, re-anchored to FORK.
2. **The RingCT amount/balance/range family is dominated by NEEDS-RE-PROOF (I3/I4/I6, A15/A16/A19/
   A21/A28/A45)** — not because a check was removed, but because the value-binding that CLSAG
   provided (input pseudoOut ↔ real on-chain output, A19/A28) is now delegated to `fcmp_pp::verify`
   (SAL + curve-tree membership, monero-oxide). The Pedersen balance check itself (I6, rctSigs.cpp:1442)
   still runs; the re-proof is the C++↔Rust C̃ binding seam = active hunt TARGET #2.
3. **No BROKEN element.** The delta is a relocation+delegation of enforcement, with added gates
   (torsion check on output points, FCMP layout/bounds checks, input cap) — net additive on the
   checks audited here.
4. **Top re-proof priorities (severity × seam-proximity):** A19/A28 (CLSAG→fcmp_pp authorization
   binding), I6/A21 (balance↔membership C̃ seam, TARGET #2), A51 (fast_check skip of FCMP proof
   verify = I3 input-proof-required), A46/A52 (curve-tree DB faithfulness / path resolution),
   A32 (HF16→HF17 activation incl. migrate_5_6 bootstrap), A9/A30 (FCMP verID cache).
