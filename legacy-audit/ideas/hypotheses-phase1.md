# hypotheses-phase1.md - CLOSED Phase-1 kill-records (H1-H13)

> Phase 1 (H1-H13) is a CLOSED clean negative; ledger A1-A22; summary table in FINDINGS.md (§3).
> These are the full per-hypothesis records, moved here from `ideas/hypotheses.md` (Cycle 25 housekeeping)
> so the active file stays small. H-numbers are STABLE and referenced by LOG / ledger / FINDINGS - do NOT
> renumber, do NOT re-audit. The active H14+ queue lives in `ideas/hypotheses.md`.

---

## H1 - Transcript-vs-decode point malleability (raw bytes hashed before cofactor clearing)
- **Invariant:** I5 (range proof binds amounts) / I8 (parse == verified).
- **Disagreement pair:** parser/encoding-vs-verifier (Frozen-Heart / torsion class).
- **Evidence (Sonnet inventory, Cycle 1, re-check):** in `bulletproofs_plus.cc::bulletproof_plus_VERIFY`, the points `V, A, L[j], R[j], A1, B` are fed into the Fiat-Shamir transcript as **raw key bytes** (lines ~841-866) BEFORE any point decoding; actual decoding is later via `rct::scalarmult8` (~931-939), which multiplies by cofactor 8 (clears torsion) and throws on invalid points rather than returning false.
- **Question:** can a torsion / non-canonical encoding of a committed point produce a transcript (challenge) consistent with a proof that `scalarmult8` then "cleans" into a valid verification - i.e. an amount outside `[0,2^64)` accepted? Does the same `V` flow unchanged into the balance sum?
- **Reachability:** likely reachable (BP+ path is the live range-proof path for v2 RingCT txs); confirm V originates from tx output commitments used by balance.
- **Sharpened (Cycle 2):** H2 showed balance sums RAW `outPk.mask` while the range proof constrains the
  cofactor-cleared `8·V`. So the precise live question is: **is `outPk[i].mask` validated canonical /
  prime-order (torsion-free) anywhere before the balance `addKeys`/`equalKeys`?** (ledger A2.) If a
  torsion component can ride on `outPk.mask`, survive the balance `equalKeys`, and shift the effective
  amount, that is the disagreement.
- **Falsifiable test:** (1) trace outPk/ctkey deserialization for any `ge_frombytes`/canonical/main-subgroup
  check on `mask`. (2) Reason whether a torsion offset can net-cancel across the balance sum yet change
  range-proof acceptance.
- **Kill criteria:** if `outPk.mask` is provably canonical/prime-order-checked before the balance sum
  (or torsion demonstrably cannot survive `equalKeys` AND cannot change `8·V`), close.
- **Difficulty:** high. **Status: KILLED as inflation vector (Cycle 3, Opus-judged).**
- **RESULT (Cycle 3):** A2 confirmed `outPk.mask` is NOT subgroup-checked (only `ge_frombytes_vartime` =
  curve+canonical, no torsion check). BUT torsion cannot inflate: group `Z/8l ≅ Z/l × Z/8`; amount lives
  only in the prime-order subgroup; full-group balance factors into an independent value-equation (l-part,
  enforced identically with/without torsion) and a value-free torsion side-constraint. Range proof
  constrains `8·V = M_l` = exactly the l-projection the balance sums ⇒ no value divergence. See ledger A2/A5.
- **Redirect:** torsion's real attack surface is the KEY IMAGE, not the balance ⇒ **see H7**.

## H2 - Range proof vs balance: same commitments? [WEAKENED - naive gap closed, Cycle 2]
- **Invariant:** I5 vs I6. **Disagreement pair:** range-vs-balance (the canonical inflation shape).
- **RESULT (Cycle 2, Opus-confirmed):** CLOSED by construction. `proof.V` is NOT in the wire format
  (`rctTypes.h`:265-279, `FIELD(V)` commented out); it is rebuilt from outPk on every parse as
  `V[i]=scalarmultKey(outPk[i].mask, INV_EIGHT)` (`expand_transaction_1` :168-170), and the verifier's
  `scalarmult8(V)` recovers exactly `outPk[i].mask` - the same commitment the balance sums
  (`verRctSemanticsSimple` :1403-1419). See ledger A1/A3. Attacker cannot supply an independent V.
- **Residual (handed to H1):** the `mask·(1/8)` then `8·V` round-trip CLEARS TORSION, so the range
  proof constrains the cofactor-cleared commitment while balance sums the RAW `outPk.mask`. Only a
  concern if `outPk.mask` is not canonicality-checked (ledger A2).
- **Status:** weakened (naive=closed; residual lives in H1). **Rank: lowered.**

## H3 - Single-vs-batch verification divergence
- **Invariant:** I5.
- **Disagreement pair:** single-vs-batch.
- **Evidence:** single-proof entry points delegate to the batch core (`bulletproof_plus_VERIFY` @799); batch folds proofs into one weighted MSM using random weights (`skGen`, ~921). A weighting/aggregation flaw can pass a bad proof only when batched (and the "single" path IS batched-of-one).
- **Reachability:** reachable - block verification batches many proofs.
- **Falsifiable test:** reason through batched-with-duplicates, reordered, and batched-with-valid-neighbors; later harness compares single vs batch verdicts.
- **Kill criteria:** if batch weighting is per-proof independent and a single false proof cannot be masked by neighbors/weights, close.
- **Difficulty:** high. **Status: CLOSED (Cycle 10, Lens F, Opus crypto-judged).**
- **RESULT (Cycle 10):** ledger A14. The kill criterion is met. Each proof's weight `weight=skGen()`
  (`bulletproofs_plus.cc`:922) is fresh LOCAL randomness drawn AFTER the proof is committed, applied uniformly
  to all of that proof's MSM scalar contributions (:961/:969/:982/:1080); the final check is a single
  `multiexp(...)==identity` (:1097). By Schwartz-Zippel, any proof with verification-residual E_i != identity
  survives the random weighted sum with probability <= 1/ell (~2^-252); weights are independent across proofs so
  errors cannot cancel; the "single" path is literally batch-of-one (weight != 0 enforced by the while loop), so
  single==batch by construction. Local-random (not FS-derived) weights are STRONGER, not weaker - the prover
  cannot predict them. No weighting/aggregation flaw.

## H4 - Aggregation cap / M-padding off-by-one (maxM, logM)
- **Invariant:** I5.
- **Disagreement pair:** parser-vs-verifier (structural-length).
- **Evidence:** `maxM = 16` caps aggregation; `logM` derived by a loop (`M <= maxM && M < V.size()`, ~849); guard `L.size() == 6+logM` (~850); global `max_length < 32` (~875). Padding outputs to next power of two (M) is a classic off-by-one / overflow site.
- **Reachability:** reachable for multi-output txs.
- **Falsifiable test:** enumerate V.size() near powers of two and at 16/17; check padded M handling and whether padding commitments are constrained.
- **Kill criteria:** if padding commitments are forced to a known value bound into the proof and balance, and counts can't mismatch output count, close.
- **Difficulty:** medium. **Status: CLOSED (Cycle 11, Opus-judged).**
- **RESULT (Cycle 11):** ledger A15. Kill criterion met. (1) **No off-by-one:** the `logM`/`M` loop
  (`bulletproofs_plus.cc`:848-850, `M=1<<logM` smallest pow2 >= V.size, capped at 16) is backed by the
  double-sided guard `M/2 < V.size() <= M` in `n_bulletproof_amounts_base` (`rctTypes.cpp`:258-268) -> M is
  forced to the exact next-pow2, so an attacker cannot mis-claim `logM`/`L.size()`. (2) **Padded slots
  [V.size,M-1] carry NO independent commitment** - zero-valued bit-decomposition; the verifier MSM iterates only
  `j < V.size()` (`:952-966`), so no extra/unconstrained value can ride a padded slot. (3) **Count-binding is
  tight:** `tx.vout.size()==outPk.size()` (`check_tx_semantic`:860) -> `expand_transaction_1` forces
  `V.size()==vout.size()` (`:167-170`) -> `verRctSemanticsSimple`:1367 `outPk.size()==n_bulletproof_plus_amounts`.
  (4) **Cap 16** redundantly enforced; V=17 rejected by `is_canonical_bulletproof_plus_layout` (:239-247) before
  the verifier. (5) **V-provenance** (the one flagged residual): `V` is absent from the wire (`FIELD(V)` commented
  `rctTypes.h`:232/267) and always reconstructed from `outPk.mask`; the base-only parse that skips reconstruction
  is used only for pruned txs (blocked pre-verify); no consensus path reaches the BP+ verifier with a stale/
  attacker V. Boundary cases {1,2,15,16,17} all correct. Strengthens A1/A3.

## H5 - Version routing skips a range/balance invariant
- **Invariant:** I7 (version routing) over I4/I5/I6.
- **Disagreement pair:** old-vs-new version (legacy BP vs BP+, RingCT type routing).
- **Question:** is there a tx version / RCT type / hard-fork path still accepted during sync that applies a weaker or skipped range/balance check (legacy `bulletproofs.cc`, RCTTypeFull/Simple/Bulletproof/CLSAG/BulletproofPlus routing)?
- **Reachability:** depends on which historical types remain consensus-valid on the pin - to be mapped in checks-coverage.md.
- **Falsifiable test:** fill the version-routing columns of checks-coverage.md; find a (type, check) cell that is "not applied".
- **Kill criteria:** if every accepted RCT type routes through an equivalent range+balance enforcement, close.
- **Difficulty:** medium. **Status: CLOSED (Cycle 12, Opus-judged).**
- **RESULT (Cycle 12):** ledger A16; grid in `checks-coverage.md`. Kill criterion met - every consensus-reachable
  RCT type routes through BOTH a range proof AND a balance check, and no weaker cell is reachable for a NEW tx.
  At HF16, `check_tx_outputs` applies 5 sequential hf-gates (`blockchain.cpp` :3106-3201) that admit ONLY
  `RCTTypeBulletproofPlus`(6) - no fall-through. The balance check `equalKeys(sumPseudoOuts,sumOutpks)`
  (`rctSigs.cpp`:1416) is UNCONDITIONAL for all simple types(2-6) before the range-proof dispatch (:1421-1460,
  a closed type-conditional branch: BP+ :1438 / BP :1445 / Borromean :1434). Legacy types(1-5) are reachable
  ONLY during historical-block sync, where block hashes are pinned by compiled-in checkpoints -> no malicious
  new-tx injection (same defense as H8/A8). The grandfathered exemption is a fixed 2-hash list (no preimage
  generalization). Full's(1) balance-in-MLSAG-last-row is settled RingCT (MRL-0005) and gated out for new txs
  since hf9 - not a live vector. **No (type,check) cell is both weaker AND reachable for a new tx.**

## H6 - verID cache skips ring-sig verification (mempool-vs-block)
- **Invariant:** double-spend / spend-authorisation (not range, but de-facto theft = inflation-adjacent).
- **Disagreement pair:** mempool-vs-block.
- **Evidence (Sonnet inventory, Cycle 1, re-check):** per-input ring-sig verification (`ver_input_proofs_rings`) is **skipped** when a matching `make_input_verification_id = H(tx_hash || serialized_mixring)` is supplied from the mempool cache (blockchain.cpp:3526-3545; tx_verification_utils.cpp:327-372). Applies to v2, RCT type <= BPP.
- **Question:** can a tx reach block validation with its ring signature never actually verified - via a verID that collides with, or is carried over from, a differently-validated tx? Does the cached ID bind everything the ring-sig check depends on?
- **Reachability:** reachable (standard mempool->block path).
- **Falsifiable test:** trace exactly what bytes feed `make_input_verification_id` and whether any ring-sig-relevant input (mixring pubkeys, message/tx_hash, commitments) is excluded from the hash; check cache key vs what the skipped verification would have covered.
- **Kill criteria:** if the verID hashes every input the ring-sig verification depends on AND is only ever set after a real successful verification of that exact object, close.
- **Difficulty:** medium. **Status:** proto. **Rank: 3** (mempool-vs-block, cheap to test; bumps H3/H4 down one).

## H7 - Key-image torsion / main-subgroup check missing (double-spend = de-facto inflation)
- **Invariant:** I1 (no double-spend) / I2 (key image torsion-free). **Disagreement pair:** encoding-vs-verifier (torsion class), but the payload is double-spend not range.
- **Why (Opus, Cycle 3):** the H1 work proved Monero's standard point decode (`ge_frombytes_vartime`) does
  NOT reject torsion. For commitments that's harmless (value-free). For KEY IMAGES it is the classic danger:
  `KI` and `KI + T` (T in the order-8 torsion subgroup) are DISTINCT 32-byte strings but represent the
  "same" spend. If the double-spend index (`have_tx_keyimg_as_spent`, a byte-keyed set) and the ring-sig
  verification both accept a torsion-shifted key image, one output could be spent up to 8x ⇒ de-facto inflation.
- **Question:** does the consensus input path reject key images outside the prime-order subgroup? Historically
  Monero added an explicit `key_image` subgroup check (multiply-by-l == identity) at/around the CLSAG era /
  a hard fork. Confirm it (a) exists on this pin, (b) is on the *consensus* path (not just wallet), (c) runs
  BEFORE the double-spend set insertion and ring-sig check for EVERY accepted tx version/RCT type.
- **Reachability:** core spend path, every RingCT tx. Highly reachable.
- **Falsifiable test:** grep `check_tx_inputs` / `rctSigs.cpp` ring-sig verify / `cryptonote_core` for
  `key_image` + (`scalarmult`/`ge_scalarmult`/`* L`/`isInMainSubgroup`/`ge_frombytes`). Find where (if anywhere)
  KI is subgroup-checked; map which tx types/versions reach it. A (version, type) cell that skips it = the bug.
- **Kill criteria:** if every consensus-accepted spend verifies `l·KI == identity` (or equivalent) before
  double-spend indexing, for all reachable versions/types, close.
- **Difficulty:** medium (mostly mechanical to locate; judgment on completeness/version-routing). **Status: CLOSED (naive form), Cycle 4, Opus-judged.**
- **RESULT (Cycle 4):** The explicit prime-order KI check EXISTS and is correct:
  `core::check_tx_inputs_keyimages_domain` (`cryptonote_core.cpp`:1073) does `scalarmultKey(ki, curveOrder())==identity()`
  (= `l·KI==O`), applied to EVERY input of EVERY tx version & RCT type, no hf gate. Ring-sig verify (CLSAG
  `rctSigs.cpp`:901/972; MLSAG :490/505) does NOT enforce it - decodes via `ge_frombytes_vartime`, rejects only
  identity - so the explicit check is LOAD-BEARING. Textbook torsion double-spend is closed on the normal path.
  See ledger A6/A7. **Residual reframed as H8 (below).**

## H8 - KI subgroup check coverage: does ver_non_input_consensus always run before a tx joins a block? (caching/fast-path bypass)
- **Invariant:** I1/I2 (double-spend / KI torsion-free) via a COVERAGE gap, not a missing check. **Disagreement pair:** mempool-vs-block + old-vs-new (caching).
- **Why (Opus, Cycle 4):** the load-bearing KI subgroup check lives in `ver_non_input_consensus -> check_tx_semantic
  -> check_tx_inputs_keyimages_domain`, the SEMANTIC/pool-entry layer - NOT inside `Blockchain::check_tx_inputs`
  (the per-block input validator has no KI subgroup check at all). Several fast/cache paths SKIP
  `ver_non_input_consensus`: (a) `nic_verified_hf_version` caching - skipped when `version==nic_verified_hf_version`
  (`tx_pool.cpp`:160); (b) `PER_BLOCK_CHECKPOINT` fast_check (`blockchain.cpp`:4056/4061, ~3037); (c) `kept_by_block`
  pop-to-pool (`blockchain.cpp`:703). So I2's safety REDUCES to a coverage invariant: *every tx that joins an
  accepted main-chain block had `ver_non_input_consensus` actually execute on this node.*
- **Question:** is there a consensus-reachable path where a tx becomes part of an accepted MAIN-CHAIN block at the
  TIP without its KI subgroup check ever running on this node - via the `nic_verified_hf_version` cache being set/
  trusted without a real prior pass, or a fluffy-block missing-tx ingestion that skips `ver_non_input_consensus`?
- **Opus prior (moderate-high it is SAFE):** checkpoint blocks have pinned hashes (can't inject a new malicious tx);
  `extra_block_txs` get an explicit `ver_non_input_consensus` at `:4061` when `!fast_check`; popped/`kept_by_block`
  txs were already validated when first accepted. No live tip injection found YET. But the `nic_verified_hf_version`
  cache + check-location split is genuinely under-audited and OVERLAPS H6's verID cache - worth one confirming sweep.
- **Falsifiable test:** trace where `nic_verified_hf_version` is SET (is it only ever a real verified hf_version after
  a genuine `ver_non_input_consensus` pass, or can an attacker/peer cause it to be trusted?); trace the fluffy-block
  missing-tx completion path (`handle_incoming_txs`/block reconstruction) and confirm it runs `ver_non_input_consensus`
  before the block is added at the tip. Cross-check against H6.
- **Kill criteria:** if every tx entering a tip main-chain block provably runs `check_tx_inputs_keyimages_domain`
  (directly or via a cache that is only set after a real pass), close. **Merge with H6** (same cache machinery).
- **Difficulty:** medium-high (control-flow + caching reasoning across pool/block layers). **Status: CLOSED (Cycle 6, Opus-judged) - merged H8+H6 both close.**
- **RESULT (Cycle 6):** Two orthogonal caches, each binding what its checks depend on. **H8/`nic_verified_hf_version`:**
  set nonzero only post-verify (`tx_verification_utils.cpp`:489) or on re-pool of already-accepted-block txs; every HF
  transition forces `tx_memory_pool::validate(new_hf)` (`blockchain.cpp`:721-725 / :4367-4377) re-adding all pool txs
  with nic=0 -> full re-exec of the KI subgroup check; `pool_supplement` is stack-transient. **H6/`input_verification_id`:**
  `H(tx_hash ‖ RESOLVED mixRing)`, re-resolved & recomputed live at skip time (`blockchain.cpp`:3530) -> skip fires only
  on byte-identical verification object; reorg-changed ring -> mismatch -> full re-verify; double-spend check runs before
  the skip (:3488). See ledger A8/A9 (both high confidence). Residuals are benign/unreachable-on-mainnet (logged in A8/A9).
- **Lens F corroboration available:** the CLSAG audit (`research/papers/clsag-audit.pdf`) treats KI prime-order as an
  EXTERNAL assumption the proof doesn't self-enforce - consistent with A6/A7 (explicit check is load-bearing & properly reached).

## H9 - Amount-decode fallibility (`h2d`) not propagated through all verRct callers
- **Invariant:** I4 (amount commitment well-formed) / I6 (balance). **Disagreement pair:** parser-vs-verifier (decode-vs-use).
- **Evidence (Sonnet git-delta, Cycle 5, re-check):** commit `2210f8518` (2026-05-01, ONE MONTH before pin) "ringct: make h2d fallible" - non-zero padding bytes in a pre-v10 long-amount commitment could pass third-party proof-checking but fail receiver scanning; the fix makes `h2d` (hash-to-scalar amount decode) return failure. Touches `rctOps.cpp`/`rctSigs.cpp`/`rctTypes.h`.
- **Question:** is the new `h2d` failure propagated and checked in EVERY consensus verRct path, or can a legacy/alternate deserialization route still hit the old silent-truncation behavior and admit a malformed amount? Does the "passes proof-check but means something else" gap have any balance/inflation consequence (not just receiver-scan)?
- **Reachability:** the legacy long-amount form is pre-v10; confirm whether it is still consensus-reachable during sync or for any accepted type at tip.
- **Falsifiable test:** read the `2210f8518` diff; enumerate `h2d`/amount-decode call sites; check each propagates failure to a reject. Reason whether the pre-fix gap could shift an effective amount vs the committed/range-proven one.
- **Kill criteria:** if every consensus amount-decode rejects on `h2d` failure and the legacy form is unreachable at/after the relevant HF, close.
- **Difficulty:** medium. **Status: CLOSED (Cycle 7, Opus-judged) - wallet-only, no consensus consequence.**
- **RESULT (Cycle 7):** `h2d` has exactly 2 call sites, both in `decodeRct`/`decodeRctSimple` (WALLET-side, only called
  from `wallet2.cpp` scan/proof-check) - `rctSigs.cpp`:1577/1611. No consensus verifier calls it. `verRctSemanticsSimple`
  balance check (`rctSigs.cpp`:1403-1416) uses ONLY Pedersen commitments (`outPk.mask`, `pseudoOuts`) + plaintext VARINT
  `txnFee` (via `d2h`, encode dir, unaffected). The encrypted `ecdhInfo.amount` is NEVER decoded by consensus. The
  pre-fix non-zero-padding case was always consensus-valid (bytes 8-31 never checked by `verRct*`) and still is; the fix
  only makes wallet decode reject it explicitly. See ledger A10.
- **Negative-space byproduct:** closes the whole CLASS of "manipulate ecdhInfo / encrypted-amount" inflation hypotheses -
  that field is outside consensus; inflation protection is entirely commitment-based (range proof + balance).

## H10 - Removed consensus rules left a gap (Lens E differential)
- **Invariant:** I5 (range) / I3 (input validity) depending on the rule. **Disagreement pair:** old-vs-new version (regression).
- **Evidence (Sonnet git-delta, Cycle 5, re-check):** three recent removals of consensus checks: `0fc5e87f2` (2025-10) removed a bulletproof-count rule from `check_tx_inputs`; `ff4e86dc4` (2025-01) removed unused range-proof types AND "fixed a serialization bug"; `51a72c120` (2025-03) removed the pruned-tx skip in `check_tx_inputs`.
- **Question:** did any removal admit a tx shape that was formerly rejected, or did the serialization-bug fix in `ff4e86dc4` change what bytes parse/verify (parse-vs-verify, ties to Lens B / old H-I8)?
- **Falsifiable test:** `git show` each commit; for each removed rule, construct the tx shape it used to reject and check whether another check still catches it.
- **Kill criteria:** if each removed rule is provably redundant (another check covers the same shape) and the serialization fix is sound, close.
- **Difficulty:** medium. **Status: CLOSED (Cycle 8, Opus-judged) - all 3 removals are redundant / wallet-local / strictly-safer.**
- **RESULT (Cycle 8):** ledger A11. (a) `0fc5e87f2` BP-count rule = REDUNDANT: `check_tx_outputs`:3092-3102
  rejects ALL bulletproof txs pre-v8 (strictly stronger than the removed "multi-output BP pre-v8"), and hf<8
  is permanently dead on the HF16 tip. (b) `ff4e86dc4` "serialization bug" = WALLET-LOCAL: the affected field
  is `tx_construction_data.rct_config.range_proof_type` in `wallet2.h` boost serialization - never on the wire,
  absent from `serialize_rctsig_base`/`get_pre_mlsag_hash`; the removed `RangeProofType` enums were
  construction-time routing only, dead at HF16 (zero remaining refs). No malleability / parse-vs-verify /
  inflation. (c) `51a72c120` removed `if(tx.pruned) return true;` = STRICTLY SAFER: removing an *accept* can
  only make validation stricter, never admit more (inflation regression impossible by construction). The pin
  (2026-06) already post-dates this 2025-03 commit, so it carries the safe behavior: a pruned tx reaching
  `check_tx_inputs` now hard-fails via `VER_ASSERT(!tx.pruned)` (`tx_verification_utils.cpp`:49). Pruned blocks
  are confined to the compiled-hash/checkpointed region (`should_ask_for_pruned_data` hard-requires
  `is_within_compiled_block_hash_area` inl:1990; an honest receiver drops any peer sending `pruned=true`
  outside it, inl:1224-1254), where the block hash is pinned -> no malicious-tx substitution (same root
  defense as H8/A8). Double-spend (`have_tx_keyimg_as_spent` :3488) runs BEFORE ring-sig verify (:3549), and
  key images live in the non-prunable tx prefix, so double-spend protection holds independently.
- **Residual (out-of-charter):** a narrow sync window (height within `m_blocks_hash_check.size()` but the slot
  hash still null -> `fast_check=false`) could route a pruned tx into `check_tx_inputs`, which then HARD-REJECTS
  the block. That is a potential liveness/availability concern, NOT inflation - noted, not pursued.

## H11 - Bulk `are_key_images_spent` batch read diverges from per-KI double-spend check (`3f964fcdb`)
- **Invariant:** I1 (no double-spend). **Disagreement pair:** old-vs-new (batch-vs-scalar code path, recently changed).
- **Evidence (Sonnet recon, Cycle 9, re-check):** commit `3f964fcdb` (2026-01) added LMDB bulk `BlockchainLMDB::has_key_images` (`db_lmdb.cpp`:3565) under one shared read txn, replacing a per-KI loop in `core::are_key_images_spent`.
- **Question:** can the batch path report an already-spent KI as unspent (off-by-one / dedup / short-circuit / fail-open-on-error / mempool-vs-chain scope) and thereby admit a double-spend?
- **Falsifiable test:** diff the commit; locate both the batch path and the consensus per-KI gate; compare for the 5 divergence modes; confirm which path consensus actually uses.
- **Kill criteria:** if the consensus double-spend gate does not use the batch path (or the batch is provably equivalent), close.
- **Difficulty:** medium. **Status: CLOSED (Cycle 9, Opus-judged) - batch path is RPC-only, not on the consensus gate.**
- **RESULT (Cycle 9):** ledger A12. The new batch `has_key_images` is reached ONLY via `have_tx_keyimges_as_spent`
  (plural, `blockchain.cpp`:3226) <- `core::are_key_images_spent` <- the informational `/is_key_image_spent` RPC
  endpoint (`core_rpc_server.cpp`:1174). The CONSENSUS double-spend gate - `check_tx_inputs`:3488 ->
  `have_tx_keyimg_as_spent` (SINGULAR) -> `has_key_image` (`db_lmdb.cpp`:3548) - is COMPLETELY UNTOUCHED by the
  commit. A false-negative in the batch (RPC) path can only mislead a wallet `rescan_spent` query; it cannot
  cause a double-spend. Both paths query the same `spent_keys` DUPSORT table via identical `MDB_GET_BOTH`; batch
  is 1:1 indexed, no early-exit, dedup-safe at the DB layer. The one structural smell (fail-open: any non-zero
  `mdb_cursor_get` rc, incl. error codes, recorded as "unspent") is IDENTICAL in the pre-existing scalar path -
  not a regression, and not consensus-reachable for double-spend. Naming near-collision (plural vs singular) is
  the only trap; the separation is clean.

## H12 - Block-level money arithmetic: emission / fee summation / uint64 overflow (NEW, Cycle 13)
- **Invariant:** I6 (balance) at the BLOCK level + emission cap. **Disagreement pair:** arithmetic/overflow + parse-vs-verify.
- **Why (Opus, Cycle 13):** the disclosure-shape pass (A17) found the one consensus-weighted idiom family is amount/money
  arithmetic. The tx-level balance (sum in = sum out + fee) is closed (commitment-based, A1/A15), but the BLOCK-level
  money checks in `checks-coverage.md` section B are still only `seed`, never inventoried: coinbase total <= reward+fees
  (`validate_miner_transaction` `blockchain.cpp`:1379 -> `get_block_reward`:1408), fee summation across all txs in a
  block, and the emission/tail schedule (`get_block_reward`, `cryptonote_basic_impl.cpp`). A uint64 overflow or a
  fee-sum mismatch here would let a miner mint more than reward+fees = direct inflation, OUTSIDE the RingCT machinery
  we've exhaustively cleared.
- **Question:** can the sum of tx fees in a block, or the coinbase output total, overflow uint64 or be miscomputed so
  that `coinbase <= block_reward + total_fees` passes while the miner actually takes more? Is `get_block_reward`'s
  emission schedule enforced exactly (no off-by-one at the tail-emission boundary)? Is the fee per tx (plaintext
  VARINT `txnFee`) summed with overflow protection across the block?
- **Reachability:** every block (coinbase) - highly reachable, consensus-critical, and NOT yet audited.
- **Falsifiable test:** inventory `validate_miner_transaction` + `get_block_reward` + the block fee-sum; check each
  addition for uint64 overflow guards (`>` checks, `add_amount`/`check_money_overflow` style); reason whether a crafted
  set of per-tx fees (each plaintext) or coinbase outputs can wrap the sum or evade the `<=` reward+fees bound.
- **Kill criteria:** if coinbase<=reward+fees is enforced with overflow-safe summation, emission is exact, and no
  plaintext-fee arithmetic can wrap, close.
- **Difficulty:** medium. **Status: CLOSED (Cycle 14, Opus-judged).**
- **RESULT (Cycle 14):** ledger A18. Money conservation is sound against inflation. Coinbase bound
  `base_reward+fee < money_in_use`=>reject (`blockchain.cpp`:1413, strict; HF13+ enforces EXACT equality :1421);
  emission correctly capped (`already_generated_coins` <= MONEY_SUPPLY :4297, no off-by-one, advanced by base_reward
  only); block-weight penalty can ONLY reduce reward (AM-GM `(2m-c)c<=m^2` => reward<=base_reward, asserted); coinbase
  output sum overflow-guarded by `check_outs_overflow` (prevalidate, :1367) before the bound; `get_block_reward`
  failure always checked. The unguarded `fee_summary += fee` (:4260) and `base_reward+fee` (:1413) additions are
  UNREACHABLE for overflow because the sum of block fees <= sum of real inputs consumed <= total emitted < 2^64
  (no in-block double-spend + range proofs + emission cap) - defense-in-depth gap, not a vector. Two NON-inflation
  observations recorded in `audit/hardening-notes.md` (HN1 missing fee-sum overflow guard; HN2 alt-chain
  already_generated_coins over-count = deflationary). **No inflation in the block-level money arithmetic.**

## H13 - CLSAG verification-equation soundness (ring-sig forgery / key-image binding) [NEW, Cycle 15]
- **Invariant:** I3 (input validity / spend authorization) + I1/I2 (double-spend / key image). **Disagreement pair:** spec-vs-code (Lens F applied to the ring signature).
- **Why (Opus, Cycle 15):** H7 confirmed the key-image SUBGROUP check exists, but the CLSAG verification EQUATION itself
  was never audited. A binding gap (an element the soundness proof assumes hashed but the code omits) would let a
  signature verify without the signer owning a ring member (forge a spend) or break the key-image binding (double-spend)
  = de-facto inflation/theft. This is the genuine unmined ring-signature core.
- **Falsifiable test:** diff `verRctCLSAGSimple` against the CLSAG paper (2019/654) - confirm mu_P/mu_C, the round
  challenge, L_i/R_i, and the message bind the full ring + I + D + C_offset + outputs/fee; check I and D subgroup handling.
- **Kill criteria:** if every element the proof requires is bound and key images are subgroup-safe, close.
- **Difficulty:** high (crypto). **Status: CLOSED (Cycle 15, Opus crypto-judged).**
- **RESULT (Cycle 15):** ledger A19. Verifier binds everything: mu_P/mu_C hash the full ring P + ring C_nonzero + I +
  D + C_offset (`rctSigs.cpp`:904-927); the round challenge binds ring + C_offset + message + both L,R every round
  (:929-976); L_i/R_i match the paper; closure `c_n==sig.c1`. `message` (get_pre_mlsag_hash, :602-679) binds
  tx-prefix + fee + pseudoOuts + outPk + range proof => non-malleable, ties the input commitment-to-zero to the
  balance. I is explicitly subgroup-checked externally (A6, used raw); D is cofactor-cleared via scalarmult8 (:897)
  => auto prime-order, and D is not a double-spend index, so the absent explicit l·D check is not a gap. Non-zero mu
  negligible under keccak RO; zero round-challenge rejected. Corroborated by the independent Aumasson&Vennard CLSAG
  audit (reviewed this exact fn, "no major issues"). MLSAG (legacy types 2-4) reachable only via checkpointed sync
  (A16/H5), not for new txs. **No ring-sig forgery or key-image-binding inflation vector.**

---

## Phase-1 ranking footers (historical snapshots, Cycles 12-15)

**Current ranking (after Cycle 15):**
**ALL hypotheses H1-H13 closed - the ring-signature core (CLSAG) is now also affirmatively sound.** Surfaces cleared:
RingCT range (I5) + tx balance (I6) + block-level money conservation (A18) + double-spend/key-image (I1/I2, A6) +
**CLSAG ring-sig verification (I3, A19)** + verification-cache coverage + version routing + the 3 disclosure idioms.
**No live inflation bug found across the entire systematic audit + the ring-signature core.** The genuine audit gap
(ring-sig equation) flagged last cycle is now closed clean.
KILLED/closed: H1 (C3+C10), H2 (C2), H3 (C10), H4 (C11), H5 (C12), H6 (C6), H7 (C4), H8 (C6), H9 (C7), H10 (C8),
H11 (C9), H12 (C14), **H13 (C15 - CLSAG verification sound)**.
**14 shapes closed, 0 live bugs.** With the ring-sig core now cleared, the (e) disclosure-readiness writeup is NO
LONGER premature - it is the recommended next move (synthesize ledger A1-A19 into a reviewable negative-results +
hardening-notes deliverable). Any further hunting needs a genuinely new attack class: MLSAG algebra (but checkpoint-
gated), the commitment-to-zero / pseudoOut construction in depth, multisig (`proveRctMG` multisig path), or
stealth-address / output-key edge cases. See the strategy review in `archive/decisions.md` (moved from BLOCKERS.md).
**Older footer (after Cycle 14):**
**ALL hypotheses H1-H12 now closed; the entire ranked + recency + spec-vs-code + version-routing + disclosure +
block-level-money surface is exhausted clean.** Affirmatively sound for the live path: range proof (I5), tx balance
(I6), double-spend (I1/I2), key-image subgroup (A6), verification-cache coverage (H8/H6), version routing (H5),
AND block-level money conservation (coinbase/emission/fee, A18). **No live inflation bug found across the full
systematic audit.** Two NON-inflation hardening observations recorded (`audit/hardening-notes.md`).
KILLED/closed: H1 (C3+C10), H2 (C2), H3 (C10), H4 (C11), H5 (C12), H6 (C6), H7 (C4), H8 (C6), H9 (C7), H10 (C8),
H11 (C9), **H12 (C14 - block money conservation sound)**. Disclosure-shape pass: no new consensus analog (A17).
**13 shapes closed, 0 live bugs.** NO ranked open hypotheses remain. The strategy-review blocker (archive/decisions.md, was BLOCKERS.md,
2026-06-06) is now PRESSING - the unblocked default (H12) is done. Recommended next moves (need human steer or pick
the unblocked one): **(e) disclosure-readiness / negative-results writeup** (a milestone deliverable - synthesize the
assumption-ledger A1-A18 into a "what was checked & proven sound" report; HIGH value now that the surface is cleared),
then a fresh hypothesis-generating vector: (b) CLSAG/MLSAG signature algebra, (c) key-image linkability/cross-tx,
(d) tx_extra/serialization parse-vs-verify edges. Next cycle should either start (e) or, if continuing to hunt,
open a NEW hypothesis class (the four lenses are spent - this requires genuinely new attack-surface ideation).
**Older footer (after Cycle 12):**
**ALL ranked hypotheses (H1-H11) now closed; the recency (Lens E), spec-vs-code (Lens F BP+), and version-routing
surfaces are exhausted.** Both inflation pillars are affirmatively grounded for the live path: range proof (I5) +
balance (I6); double-spend (I1/I2) confirmed; caching coverage (H8/H6) sound; recent deltas (H9/H10/H11) clean.
Remaining un-run: **the disclosure-shape idiom pass** (Lens F part 3) - read the 3 historical disclosure writeups
for the *idiom* of shipped Monero inflation/double-count bugs, map each to I1-I8, hunt an analog not yet covered.
This is the best remaining shot at a NOVEL shape and the last queued task before the surface is fully mined out.
KILLED/closed: H1 (C3+C10), H2 (C2), H3 (C10), H4 (C11), **H5 (C12 - version routing sound)**, H6 (C6), H7 (C4),
H8 (C6), H9 (C7), H10 (C8), H11 (C9).
**12 shapes now closed, 0 live bugs, 0 blockers.** Next cycle = **disclosure-shape pass** (divergent search for a
new hypothesis class from the 3 writeups: 2017 key-image, 2018 burning-bug, 2018 0.13 multi-count/inflation).
**After it, log a STRATEGY-REVIEW blocker** for the human: the ranked/recency/spec-vs-code/routing surfaces are
all closed clean, so the next vector needs human steer - candidates: (a) CLSAG/MLSAG signature algebra (deeper than
the KI-subgroup check), (b) key-image linkability / cross-tx, (c) fee & money-supply arithmetic / uint64 overflow
across a block, (d) tx_extra & serialization parse-vs-verify edges, (e) coinbase/emission (`validate_miner_transaction`),
(f) a from-scratch differential of the whole verRct path vs MRL-0005. Recommend (c) or (e) as freshest-unmined.
