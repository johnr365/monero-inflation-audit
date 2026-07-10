# invariant-map.md - anti-inflation invariants -> enforcement symbols

Anchor doc. Each invariant maps to its **best-known** enforcement symbol(s) on the pinned
commit `101e6071…`. `?` = not yet confirmed by reading (seed, do not trust). Cite `file::symbol`.

Seeded in Cycle 1 from recon greps; **not yet verified by tracing** except where noted. The
first real deliverable is the Lens A trace, not this table's completeness.

## RingCT-level (per transaction)

| # | Invariant | Best-known enforcement | Status |
|---|---|---|---|
| I1 | Every input key image is unique (no double-spend) | `blockchain.cpp::have_tx_keyimg_as_spent` (:3488 in `check_tx_inputs`, runs before ring-sig :3549); in-block dup `check_tx_inputs_keyimages_diff`; CLSAG binds I into R_i (A19); AA4/AA10 sweep (A26+A27) found no remotely-reachable non-determinism or fail-open bypass on the core path (DB-error-as-unspent is local-corruption-only, HN4); output-key resolution + hf-version + reorg-weight state all confirmed pure fns of chain data (A27); mempool/block caches honor only correctly-bound entries & the double-spend check is never skipped by a cache hit, fluffy + kept_by_block re-validate fully at block-add (A30); reorg/alt-chain has no exploitable asymmetry (A33): the alt-block path DEFERS all per-tx validation but the reorg executor re-runs the IDENTICAL full gauntlet on every alt block (`switch_to_alternative_blockchain` -> `handle_block_to_main_chain` :1184, no suppression flag) with rollback-on-failure, and alt-chain storage is not consensus state | **confirmed (H7/H8/H13, H16 fully C27+C28, H19/AA6 C31, H22/AA9 C34)** |
| I2 | Key image is in the prime-order subgroup (torsion-free) | **`check_tx_inputs_keyimages_domain` (`cryptonote_core.cpp`:1073)** `l·KI==O`, all versions/types. Ring-sig does NOT enforce it (A7) so load-bearing. Coverage CONFIRMED (Cycle 6): cache skip is post-verify-only + HF-transition `validate()` backstop (A8). | **confirmed (Cycle 6)** |
| I3 | Spend authorization: signer owns a ring member; output exists & mature | CLSAG soundness (A19 - binds full ring+I+D+C_offset+message); ring-member-exists hard-fail (`scan_outputkeys_for_indexes` size-mismatch reject) + count-match (no uninit slot) + (pubkey,commitment) DB-sourced atomically & `mixRing==`DB asserted (`tx_verification_utils.cpp`:61) + no pre-RCT/RCT type confusion (amount-partitioned, legacy `zeroCommit(V)` spend sound) (A28); the DB pairs trusted at verify time are written FAITHFULLY: block commit is atomic & the stored-object round-trip is byte-faithful (A46 extends A28 read-side -> write-side); maturity `is_tx_spendtime_unlocked` (:3748) | **confirmed (H13, H17/AA5 C29; write-side A46)** |
| I4 | Every RingCT amount commitment is well-formed | `V` rebuilt from `outPk` on parse (A1); count-bound to vout (A15); never attacker-supplied | **confirmed (H2/H4)** |
| I5 | Every hidden output amount in range `[0, 2^64)` (range proof) | `bulletproof_plus_VERIFY` - FS transcript binds V before challenges (A13), batch Schwartz-Zippel-sound (A14), M-padding tight (A15); the underlying multiexp/field/hash-to-point primitives expose no consensus-accept-flipping defect (A34: MSM==identity over scalarmult8-cleared prime-order points + random batch weight; canonical encoding) | **confirmed (H1/H3/H4, Lens F, H23/AA11 C35)** |
| I6 | Balance: `sum(in pseudo-out commitments) = sum(out commitments) + fee*H` | `rctSigs.cpp::verRctSemanticsSimple` :1403-1419 (`addKeys`/`equalKeys`); count-bound BOTH sides - outputs A15, inputs A21 (pseudoOuts==CLSAGs==mixRing==vin); EC-point sum overflow-proof (A31); the equality is injective on canonical re-serialized bytes and torsion on commitments is value-free at the primitive level (A34) | **confirmed (Cycle 3); torsion-robust (A5/A34); both-sides count-bound (A15/A21)** |
| I7 | Tx version/type cannot route around any of I1-I6 | `check_tx_outputs` 5 hf-gates admit only BP+ at tip; balance unconditional for all simple types; legacy checkpoint-gated (A16); HF-TRANSITION sound (A32): the activation block is validated under the NEW rules (`HardFork::add` `height+1` lookahead `hardfork.cpp`:155 flips current_fork_index via the predecessor), carried pool txs re-validated at the boundary (`validate(new_hf)` + block-inclusion check_tx_inputs, A8/A30), and the inflation invariants are hf-INDEPENDENT (hf-gates restrict only allowed proof TYPE, never disable balance/range/cap) so no weaker construction rides the N->N+1 boundary; every mainnet boundary checkpoint-pinned, none upcoming (A20) | **confirmed (H5, H21/AA8 C33)** |
| I8 | Parsed tx bytes == the object consensus verifies (parse == verified) | `V` not on wire / rebuilt (A1/A3); `h2d` wallet-only (A10); V-provenance exhaustive (A15); deser canonical-strict + injective: overlong-varint / trailing-byte / bad-RCT-type rejected, unknown variant-tag rejected (A24/A25); lax block-tx parse is split-safe (uniform per node, canonical txid - A25/HN3); CLSAG signature scalars (s_i, c1) are sc_check-canonical at verify so non-canonical scalars cannot ride a second valid signature, and the double-spend key image is independent of all sig scalars (A29) | **confirmed (H2/H9/H4, H15/AA3 C24+C26, H18/AA2 C30)** |

## Transaction / block boundary (block-level section of boundary-audit.md)

| # | Invariant | Best-known enforcement | Status |
|---|---|---|---|
| B1 | Coinbase total <= block-reward formula + total fees; no extra coinbase outputs | `validate_miner_transaction` :1413 strict `<` (HF13+ exact `==` :1421); output sum overflow-guarded `check_outs_overflow` (A18) | **confirmed (H12)** |
| B2 | Emission schedule / tail emission enforced | `get_block_reward` :85-93; `already_generated_coins` capped at MONEY_SUPPLY (:4297), no off-by-one; weight-penalty only reduces (A18) | **confirmed (H12)** |
| B3 | Fee non-negative, no overflow when summed across block; fee in balance == fee credited to miner | `fee_summary` (:4260); overflow unreachable (supply<2^64) - HN1; per-tx fee bound by RingCT balance (A18); cross-mechanism extremes sound - `base_reward+fee`/`fee_summary` wraps are deflationary-direction only, txnFee balance-bound, coinbase exact-== at HF16 (A31) | **confirmed (H12, H20/AA7 C32); HN1** |
| B4 | Legacy / non-RingCT (cleartext) input amounts summed correctly, no overflow, can't bypass RingCT balance | A50/H46: v1 plaintext balance is v1-gated + strict (`amount_in <= amount_out` -> reject, `cryptonote_core.cpp`:877-890); BOTH input & output sums overflow-guarded before the version branch (`check_inputs_overflow`/`check_outs_overflow` wrapping-add, `cryptonote_format_utils.cpp`:877-899); for v2 the plaintext branch is skipped so a cleartext input amount cannot bypass the commitment-space RingCT balance; a new v1 tx is rejected at the tip (`min_tx_version=2` for hf>=6=HF_VERSION_ENFORCE_RCT, tip HF16, `blockchain.cpp`:3444), v1 only via the vanished `n_unmixable` exception. Residual HN8 (v2 input amount not zero-enforced = dead-weight, non-inflation). | **confirmed (H46 C52, A50)** |
| B5 | No duplicate output/key-offset refs within a tx; no duplicate key images across txs in a block; no duplicate TX double-indexed | A46/AA35: a within-block duplicate txid is blocked by 3 independent DB-layer throws that each abort the atomic write txn - `TX_EXISTS` on the 2nd tx record (`db_lmdb.cpp`:912), `KEY_IMAGE_EXISTS` on repeated key images (`add_spent_key` :1268), `MDB_KEYEXIST` on `tx_outputs` (INTEGERKEY :1139); miner_tx collision also caught by TX_EXISTS (added first). No in-mem dedup set; backstop is DB-reject + atomicity (A46). | **confirmed (H41/AA35 C48, A46)** |
| B6 | Block-level aggregation: cumulative supply consistent; block commit atomic | A46/AA28: block commit is ONE LMDB write txn (`batch_start` :3870 -> single `batch_stop` commit :3947); `bi_coins`=already_generated_coins is written in the SAME txn as outputs+spent-KIs (:821/839), so the supply counter cannot commit without its outputs/KIs (or vice versa); mid-block throw aborts the whole txn (LMDB copy-on-write all-or-nothing). | **confirmed (H41/AA28 C48, A46)** |

## Notes
- **Structural finding (Cycle 1):** the single-proof BP+ entry points delegate to the batch
  core (`bulletproof_plus_VERIFY` @799), so I5 is enforced by batched MSM logic even for a
  single proof. Single-vs-batch (Lens C) is therefore central, not a side lens.
- Resolve `?` cells by tracing, not guessing; each resolution -> an `assumption-ledger.md` row.
- **Serialization is canonical-injective, faithful-binary (A56, H36/M2; backs I7 + the deser side of A23/A24/A37):**
  the REAL parser (parse_and_validate_tx_from_blob) admits ONLY the unique canonical encoding of a tx - parse->serialize
  is a fixed point with stable txid; overlong varints / trailing bytes / truncation are rejected; a 20k-iter byte-mutation
  fuzz found 0 cases where an accepted blob reserialized to different bytes (5172 accepts). No malleability seam.
  Bounded to a v1 tx shape (v2/RingCT + block blobs still rest on the static A24/A37 argument). experiments/M2/M2-RESULTS.md.
- **FAITHFUL-BINARY confirmation done (A55, H35b/Track B B2; backs I5/I6, confirms A35/A36/A38/A39):** the 5 load-bearing
  Phase-4 closes re-derived in pure Python were re-run through the REAL Monero verifiers (verRctSemanticsSimple /
  verRctNonSemanticsSimple / bulletproof_plus_VERIFY) on the exact aa19 adversarial inputs - 6/6 verdicts match, 0
  disagreements (the one apparent disagreement was a driver bug: sc_add reduces mod l, corrected -> agrees). The model
  and the compiled consensus code agree. experiments/trackB/B2-RESULTS.md. (H36/M2 deser-fuzzing now unblocked.)
- **Version/type routing whitelist is tight at HF16 (A54, H40/AA27; backs I7):** the only new-tx construction that
  passes all check_tx_outputs hf-gates is v2 + RCTTypeBulletproofPlus; every weaker/legacy type (Borromean/MLSAG/older
  BP/CLSAG/cleartext-v1) is rejected, unknown future types hard-abort (fail-safe). The 2 exceptions are 2 hash-pinned
  historical MLSAG txids (fully verified, not a new-tx path) + the n_unmixable v1 path (= B4/A50, still balance+overflow
  +ring checked). >> all 4 AA24-27 assurance re-walks (A51-A54) now CLOSED clean. <<
- **No fail-open error channel on the accept path (A53, H39/AA26; backs I1/I7):** every consensus validator's error /
  exception / missing-data path nets to REJECT - check_tx_inputs has 0 catches (exceptions propagate to add_new_block's
  reject-catch), handle_block_to_main_chain's 2 catches both set m_verifivation_failed+return false, scan_outputkeys's 6
  catches all return false, CATCH_ENTRY_L0(...,false) at the core entry. The 3 return-true ACCEPT paths reduce to
  A51/A30/A47 (none attacker-reachable). HN4 (DB-error in KI check) re-confirmed fail-closed.
- **DB ring-member integrity holds across prune/reorg/pop (A52, H38/AA25; extends I3/A28):** ring resolution is by
  EXACT (amount, amount_index) dupsort key, so a pop/reorg/prune desync can only yield a MISSING index (-> OUTPUT_DNE ->
  verify reject, fail-closed), never wrong data at a valid index; add/remove are exact inverses (12/12 tables), pop is one
  atomic LMDB txn (A46), and prune touches only prunable witness data, never the output-resolution tables. HN9:
  remove_spent_key silent MDB_NOTFOUND skip fails deflationary (blocks a spend, never a double-spend).
- **Fast-path suppression is checkpoint-gated (A51, H37/AA24; backs I1/I7/B1/B2):** every consensus check the
  PER_BLOCK_CHECKPOINT fast path skips (PoW, ver_non_input_consensus, check_tx_inputs) fires only when the block hash
  matches a compiled `blocks.dat` hash-of-hashes entry, so a novel attacker tip block always full-validates; the
  coinbase reward cap (`validate_miner_transaction`) and DB KI-dedup (`KEY_IMAGE_EXISTS`) run unconditionally even in
  the fast zone. Regression-watch: safe only while the compiled hash-of-hashes is trusted and the tip full-validates.
- **Parallel-verify aggregation is FAIL-CLOSED (A47, H42/AA29; spans I1/I5/I6):** the per-tx/per-proof verifiers
  (range, CLSAG/MLSAG, v1-ring) run across a thread pool, but every results container defaults to `false`, the
  reduction is a strict AND (`if(!waiter.wait()) return false;` then any-false-rejects), and both threadpool exception
  paths (worker `set_error()` + inline-throw caught at function level) force REJECT. So a worker's silent failure can
  never turn a bad proof into an accepted block. CONDITIONAL on the per-proof verifiers' boolean-correctness (separately
  closed: A19/A29 CLSAG, A13/A14/A34/A38 range/BP+).
