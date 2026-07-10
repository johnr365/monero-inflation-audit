# hypotheses.md - living, ranked list

Pinned commit `101e6071…`. Each hypothesis: invariant broken / disagreement pair /
**consensus-reachability** (required - can the shape reach consensus validation on this
pin & hard-fork path?) / falsifiable test / kill criteria / difficulty / status.
Ranked by **disagreement potential** (two-components-disagree > pure crypto break).
Judgments here are Opus-made; subagent inventories are evidence, not verdicts.

Status vocab: `proto | open | promoted | weakened | killed`.

---

**H1-H13 (Phase 1, closed) -> `ideas/hypotheses-phase1.md`.** This active file holds only the H14+ entries
and the Phase-2 queue footer.

---

**PHASE 2 (expansion, Cycle 21+) - HUMAN-PRIORITIZED QUEUE.** Phase 1's H1-H13 closed the enumerated per-mechanism
surface (clean negative, `FINDINGS.md` = the Phase-1 result, NOT final). Phase 2 drills the axiom layer
(primitives/encodings/interactions) per `ideas/attack-angles.md`. **Run-mode: controlled breadth** - 1 judged
hypothesis/cycle, up to 2 independent recon sweeps. Queue below is the historical ordering; the LIVE
frontier/cursor lives in `STATE.md` - continue from there, NOT by re-starting at H14:
- **H14 / AA1 (+umbrella): CLOSED (Cycle 23, Opus crypto-judged) -> ledger A23.** Key-image byte encoding is
  CANONICAL: `ge_frombytes_vartime` rejects y>=p (`crypto-ops.c`:1362-1366, all 19 non-canonical values) AND the
  x==0 negative-sign encoding (:1415-1416); torsion (KI vs KI+T = distinct points) is rejected by the A6 subgroup
  check. So every accepted KI point has exactly ONE valid 32-byte encoding -> the raw-byte-keyed spent-set
  (`has_key_image`/`compare_hash32`) is a faithful identity index -> NO two-encodings-one-point double-spend. The
  decode gate is hit by BOTH `check_tx_inputs_keyimages_domain` (via `scalarmultKey`) AND the CLSAG verifier (via
  `precomp`), both mandatory for any accepted tx (A8 coverage). VERIFIES the Cycle-3 asserted-but-unread canonical
  claim. Umbrella inventory: other identity sites NOT byte-canonicality-vulnerable for inflation - ring members
  integer-indexed (DB pubkeys); tx_hash over canonical re-serialization; balance `equalKeys` over re-encoded sums;
  output-key non-uniqueness = wallet-layer (A17). FORWARD-FLAG to H15: tx_hash-over-re-serialization means two wire
  blobs could map to one txid -> the deserializer-strictness question.
- **H15 / AA3: CLOSED (Cycle 24 core -> A24; Cycle 26 residuals -> A25; Opus-judged).** Deserialization is
  canonical-strict on the consensus tx-acceptance path: overlong varints rejected (`varint.h`:107), trailing
  bytes rejected (`serialization.h` eof check), malformed RCT-type bytes rejected (`rctTypes.h`:339/437). Store
  & relay use the RECEIVED bytes (not re-normalized) - but that is SAFE because the parser is deterministic and
  identical across nodes, so only canonical blobs are ever accepted/propagated (no accept-vs-reject split), and
  the positional archive + canonical varints + no-trailing make the parse INJECTIVE (one struct <-> one valid
  blob => no two-blobs-one-txid malleability; resolves the A23 forward-flag). RESIDUALS now RESOLVED (A25):
  (a) an unknown / out-of-range boost::variant TAG for `txin_v`/`txout_target_v` is REJECTED at parse
  (`variant.h`:96-100 terminal `set_fail`; tag = raw 1-byte uint8, regs `cryptonote_basic.h`:641-648) plus a
  post-parse `typeid` guard (`blockchain.cpp`:3482, `check_output_types`:961-991); (b) the lax overloads are
  split-safe - `_prefix_from_blob` is txpool-maintenance-only (already-accepted txs), `_base_from_blob` parses
  block/pruned txs UNIFORMLY across nodes (deterministic, canonical txid) so trailing-byte tolerance is at most
  benign relay malleability, not a fork (recorded as NON-inflation note HN3).
- **H16 / AA4 + AA10: FULLY CLOSED (Cycle 27 core A26 + Cycle 28 residuals A27, Opus-judged).** 3 residuals
  resolved C28: (a) output-key resolution is exact-keyed `MDB_GET_BOTH` + scan_table keyed-access-only +
  offset-ordered result vectors + amount-partitioned parallel fetch behind a barrier => pure fn of (tx, DB);
  (b) hf-version is a pure fn of chain history (mainnet fork thresholds all 0 => height-scheduled, voting
  bypassed; only time() use is the non-consensus get_state UX warning); (c) reorg cumulative-weight /
  already_generated_coins recomputed from DB per block, the A8 set-site residual moot (mempool check_fee only,
  m_blockchain_lock-guarded). NO inflation/non-determinism vector; divergence sources are compile-time/nettype
  only. [original CORE record:] Swept the
  core consensus tx/block validation path for non-determinism (AA4) and fail-open/control-flow (AA10) with 2
  differently-framed Sonnet sweeps. NO new inflation/double-spend vector: AA4 candidates are non-verdict-affecting
  or fail CLOSED (mining-template-only sorts; warning-only rate check; keyed lookups; deterministic block-weight
  median; parallel verRct/ring-sig verifiers AND-combine default-false slots -> conservative reject on any race);
  the future-time rule is the standard self-healing one. AA10 candidates are already-closed or non-reachable: the
  PER_BLOCK_CHECKPOINT fast_check skip + nic + verID caches = A8/A9/A11/A20; balance IS re-checked for block txs
  via ver_non_input_consensus(extra_block_txs) `blockchain.cpp`:4061; trailing-byte = A24; release-stripped asserts
  are OOM/overflow-only. One NON-inflation note HN4 (spent-KI lookup fails open on a non-NOTFOUND LMDB error -
  local-corruption-only). RESIDUALS carried (not stamped safe): (a) LMDB output-key resolution order feeding
  m_scan_table; (b) hard-fork version vote-count determinism; (c) alt-chain reorg fee/weight state.
- **H17 / AA5: CLOSED negative (Cycle 29, Opus crypto-judged) -> ledger A28.** Ring (pubkey, commitment) pairs are
  DB-sourced atomically and `mixRing` is rebuilt from the DB then asserted equal to any wire ring
  (`tx_verification_utils.cpp`:61); amount-partitioned DB lookup makes pre-RCT/RCT type confusion impossible; the
  `vin.amount!=0` legacy spend is sound (`zeroCommit(V)` pins input value to V via CLSAG commitment-to-zero);
  existence hard-fails, count-match blocks uninitialized slots, coinbase maturity enforced per member; double-spend
  = I1. NO inflation vector. Non-inflation residue -> HN5 + 2 observations. [original promotion record:]
  Ring-member / referenced-output validity + key/commitment pairing (I3).
  **Inflation reduction:** CLSAG proves the signer owns one ring member and that `pseudoOut - C_i(real)` opens to
  zero (A19), so the input-side balance sum over `pseudoOuts` (A21) is sound ONLY IF each ring member's commitment
  `C_i` fed into `mixRing` is the genuine on-chain commitment of a real output, fetched atomically with its pubkey.
  If an attacker can make `C_i` (or the pubkey it is paired with) attacker-favourable, they can make `pseudoOut`
  commit to more than the real output holds -> input-side inflation that balance cannot catch.
  **Disagreement-pair / kill criteria:** H17 is KILLED (closed negative) iff for every consensus-reachable input:
  (i) every referenced ring member EXISTS or the tx is rejected (`OUTPUT_DNE` -> hard fail), and is mature/unlocked
  (`is_tx_spendtime_unlocked` :3748); (ii) the (pubkey, commitment) pair entering `mixRing[i][j]` comes from the
  SAME DB row (no cross-row mix), with the commitment never attacker-supplied; (iii) amount/type routing is sound -
  a RingCT input (`vin.amount==0`) resolves the STORED commitment and a pre-RCT input the SYNTHESIZED
  `zeroCommit(amount)`, with NO path letting one be substituted for the other (the inflation-critical cell); (iv)
  an out-of-range / past-tip absolute output index is rejected, not silently accepted. H17 SURVIVES if any cell
  admits a mispaired/substituted/phantom commitment on a new-tx path. Ledger as A28.
- **H18 / AA2: CLOSED negative (Cycle 30, Opus crypto-judged) -> ledger A29.** CLSAG verify `sc_check`s every
  `sig.s[i]` and `sig.c1` (`rctSigs.cpp`:884-886) -> non-canonical scalars rejected at verify (the `s+l`
  malleability is blocked); the double-spend key image is a wire field independent of all signature scalars, so
  scalar manipulation cannot evade the spent-set; no consensus byte-compare gates on a scalar (only on points).
  NO inflation/double-spend vector. **Tier-1 (H14-H18) now fully closed clean.** [original promotion record:]
  Scalar non-canonicality (CLSAG `s_i`/`c1`, masks) -> malleability, and whether
  it ever flips a consensus IDENTITY / double-spend / balance decision (I3/I8). **Inflation reduction:** since
  `s` and `s+l` give identical group ops (`l·G=O`), a non-reduced scalar yields a SECOND valid signature on the
  same logical spend; this is only an inflation/double-spend vector if (i) the second encoding produces a
  DIFFERENT key image (it does not - `I` is a separate vin field, not derived from `s`), or (ii) a consensus check
  byte-compares a scalar or lets a non-reduced scalar change an equation/serialization/identity outcome
  (e.g. an unreduced `c1` accepted at the closure compare, or a scalar feeding a hash inconsistently across nodes).
  **Disagreement-pair / kill criteria:** H18 KILLED iff (a) the CLSAG closure pins `c1` canonical (recomputed
  canonical `c_n` byte-compared to `sig.c1` -> a non-canonical `c1` is rejected); (b) `s_i` malleability changes
  ONLY the txid (over the prunable hash), not the key image, so the duplicate is deduped by the spent-set -> no
  double-spend; (c) no consensus balance/identity decision depends on a scalar's byte form. H18 SURVIVES if any
  non-canonical scalar flips a double-spend/identity/balance verdict or forks consensus. Likely thin. Ledger A29.
- **H19 / AA6: CLOSED negative (Cycle 31, Opus-judged) -> ledger A30.** Adversarial re-walk of both verification
  caches found no wrongful skip: verID binds (tx_hash, resolved mixring) and a hit skips ONLY ring-sig math - the
  against-chain double-spend check runs unconditionally before it (`blockchain.cpp`:3488 < :3528); NIC is
  hf_version-keyed + HF-invalidated; fluffy + kept_by_block re-validate fully at block-add (the one consensus skip
  is the compiled-checkpoint shortcut A8/A11/A20). NO inflation/double-spend vector. Pool-hygiene residue -> HN6.
  [original promotion record:] Mempool-vs-block validation divergence (I1/I7). **Inflation reduction:** the
  two verification caches let block-inclusion SKIP work the mempool already did - `input_verification_id` (verID,
  `blockchain.cpp`:3526) skips ring-sig verify; the `ver_non_input_consensus` result keyed by
  `nic_verified_hf_version` (`tx_pool.cpp`:160) skips the semantic re-check (which carries the KI-subgroup check,
  ring-member-diff, balance/range). H6/H8 (A8/A9) already proved the caches BIND the right object (verID =
  H(tx_hash ‖ serialized mixring)) and are set ONLY post-successful-verify, with an HF-transition `validate()`
  backstop. **Residual (this cycle):** the ADVERSARIAL re-walk - is there any (tx, chain-state) pair where a cached
  "verified" is honored but the block-context rules differ, so an invalid (inflating/double-spending) tx rides in?
  Three prongs: (i) every set-site/skip-site of BOTH caches, asking what binds the cache key to the EXACT object +
  chain-state validated (e.g. a reorg changing ring resolution, or an HF boundary changing the rule set); (ii)
  fluffy-block missing-tx completion - where do completing txs come from and are they consensus-validated in block
  context; (iii) `kept_by_block` - confirm it relaxes only RELAY policy (fee/weight/version), never a consensus
  check. **Disagreement-pair / kill criteria:** H19 KILLED iff every block-inclusion path either runs full
  consensus validation OR honors a cache whose key provably binds the same object AND is invalidated by any
  chain-state/HF change that would alter the verdict; SURVIVES if a cache hit can carry a stale/cross-context
  "verified" into a block. Ledger A30.
- **H20 / AA7: CLOSED negative (Cycle 32, Opus-judged) -> ledger A31.** Reward/penalty/fee composition and the
  RingCT balance sum stay sound at every boundary: penalty is a scaled product (no underflow), coinbase bounded
  exact `==base_reward+fee` at HF16, un-guarded adds are deflationary-direction only, balance sum is EC-point
  (no integer overflow) with ~180-bit mod-l margin, txnFee balance-bound. NO inflation; maps to A15/A18/A21/A22.
  [original promotion record:] Cross-mechanism arithmetic interaction at extremes (I6/I9). **Inflation
  reduction:** each mechanism is individually bounded - RingCT balance (A1/A5/A15/A21), emission cap + coinbase
  bound + weight-penalty-only-reduces (A18), supply provenance (A22). The residual is COMPOSITION: at boundary
  values (block weight near 2×median, fee_summary near overflow, base_reward+fee combination, partial_block_reward
  HF2-12 branch, max in/out/ring counts) can two individually-correct checks leave a gap so the miner coinbase
  exceeds base_reward+fees, or the balance sum wraps/double-counts -> net mint? **Disagreement-pair / kill
  criteria:** H20 KILLED iff (a) `validate_miner_transaction` bounds coinbase by base_reward+fee_summary with no
  intermediate overflow/underflow reachable (supply<2^64 keeps every sum in range - HN1), (b) the weight penalty
  provably only reduces reward at every weight incl. the 2m boundary (AM-GM, A18 :125), with no underflow making
  reward wrap large, (c) the partial_block_reward branch is either legacy-unreachable at the tip or also bounded,
  (d) the balance sum cannot wrap mod l at max counts (range proofs + count caps A15/A21, l~2^252 vs <2^70 reach).
  SURVIVES if any extreme composition mints. Likely maps to existing bounds. Ledger A31.
- **H21 / AA8: CLOSED negative (Cycle 33, Opus-judged) -> ledger A32.** No inflation/double-spend at any HF
  boundary. The activation block is validated under the NEW rules (`HardFork::add` advances current_fork_index via
  a `height+1` lookahead `hardfork.cpp`:155, so the predecessor flips the version before the activation block at
  H_act is processed - Sweep-1's "old-N" narrative refuted by Opus); carried pool txs are re-validated at the
  boundary (`validate(new_hf)` `blockchain.cpp`:4376 under lock + block-inclusion check_tx_inputs A8/A30); the
  inflation invariants (balance/range/coinbase-cap/key-image) are hf-INDEPENDENT (hf-gates only restrict allowed
  proof TYPE/structural limits, never disable value conservation - a stale slip at most selects an older-but-sound
  verifier A16); every mainnet boundary is checkpoint/hash-pinned with none upcoming (A20). NO vector. Residual
  (low, non-mainnet): get_ideal-vs-get_current lag under threshold>0 = the carried A8 set-site residual.
  [original promotion record:] Hard-fork transition window (I7). **Inflation reduction:** a consensus rule
  that changes exactly at an HF boundary block (a now-forbidden construction - weaker RCT type A16/A20, banned
  output type, lower min-mixin, nonzero unlock_time, larger output count) could mint/double-spend IF the boundary
  block's txs are validated under the OLD (weaker) hf_version while being committed to the NEW-rule chain, or if a
  pool tx admitted under the old rules rides into a new-rule block without re-validation. Prior bounds that likely
  cover it: A8 (every HF transition calls `tx_memory_pool::validate(new_hf)` re-adding all pool txs with nic=0 ->
  full re-exec; pop `blockchain.cpp`:721-725, add :4367-4377), A20 (the last real boundary HF16 height 2,689,608
  sits ~1M blocks below the last checkpoint 3,661,900 -> the activation block and its neighbourhood are hash-pinned;
  no future HF scheduled at the pin), A16 (check_tx_outputs 5 hf-gates), A26/A27 (hf_version = pure deterministic
  fn of height, mainnet thresholds all 0). The A8 RESIDUAL is the live thread: set-sites key on `get_ideal_hf_version`
  while `validate()` keys on `get_current_version` - flagged moot on mainnet (ideal==current once forks lock) but
  UNVERIFIED for the exact boundary-block ordering. **Residual (this cycle):** the precise temporal ordering at an
  activation block - (i) when `get_current_version`/`get_ideal_version` flips relative to when the boundary block's
  own txs are validated (under N or N+1?); (ii) is `validate(new_hf)` invoked before any old-pool tx can be mined
  into a new-rule block; (iii) is there any rule that LOOSENS (not tightens) across a boundary, the direction that
  would let a now-forbidden construction ride in; (iv) the `get_ideal` vs `get_current` set-site discrepancy under
  a real boundary. **Disagreement-pair / kill criteria:** H21 KILLED iff at every HF boundary (a) the block-inclusion
  validation of the activation block's txs uses the SAME hf_version that the chain commits the block under (no
  old-rule tx admitted to a new-rule block), (b) the pool re-validates all carried txs at the transition before they
  can be mined (A8 backstop fires unconditionally and pre-mining), (c) every changed rule TIGHTENS or is checkpoint-
  gated for the legacy side (A16/A20), and (d) the boundary neighbourhood is hash-pinned/checkpoint-protected so no
  attacker block can be substituted at the transition. SURVIVES if any boundary admits an old-rule (weaker) tx into a
  new-rule block, or a now-forbidden construction rides the transition -> inflation/double-spend. Likely maps to
  A8/A16/A20/A26. Ledger A32.
- **H22 / AA9: CLOSED negative (Cycle 34, Opus-judged) -> ledger A33.** No reorg/alt-chain validation asymmetry
  mints. The alt-block path `handle_alternative_block` (`blockchain.cpp`:1916-2180) runs NO per-tx value-conservation
  check on `b.tx_hashes` (no check_tx_inputs / double-spend / ring-sig / RingCT balance / validate_miner_transaction;
  its only tx loop :2090-2125 is weight-accounting) - it DEFERS all of it. The reorg executor
  `switch_to_alternative_blockchain` (:1147-1267) then re-runs the IDENTICAL full gauntlet on every alt block via
  `handle_block_to_main_chain(bei.bl,bvc)` (:1184; the 2-arg overload :2903-2908 builds an empty pool_supplement and
  calls the full 4-arg path - no suppression flag), and on ANY failure rolls back to the original chain and removes
  the bad alt blocks (:1188-1207, Opus-verified lynchpin). Alt-chain storage is not consensus state (stored in a
  separate alt DB table, :2167), so every alt-add weakness is pure deferral whose target is the full swap-time
  validation. Residual worries each resolved: HN2 inflated `already_generated_coins` (:1970) feeds only alt difficulty
  metadata, recomputed/capped at swap (A27c); kept_by_block pool admission = HN6/A30 (pool != consensus, block-add
  re-checks); verID skip recomputes the ID from freshly-DB-resolved rings so a reorg-changed ring forces re-verify
  (:3528-3534, A30); fast_check can't match an attacker block's novel hash (compiled hash-of-hashes, A20). NO vector.
  Residual = REGRESSION-WATCH: soundness rests on the swap re-validating, so a future "trust alt-add" refactor would
  open a hole. [original promotion record:] Reorg / alt-chain validation asymmetry (I1/I9). **Inflation reduction:**
  a malicious miner builds a private alt chain whose blocks contain a double-spend / fabricated-balance / over-reward
  coinbase tx; if the alt path admits these blocks with weaker validation than the main path and they are NOT fully
  re-validated when the alt chain wins a reorg, the invalid block becomes spendable main-chain state -> inflation/
  double-spend. Known prior: HN2 (alt-chain already_generated_coins over-count, deflationary). **Disagreement-pair /
  kill criteria:** H22 KILLED iff (a) every consensus check that fires on the main path also fires - on the SAME
  block bytes - when an alt block is applied to the main chain during a reorg, (b) that application goes through the
  full `handle_block_to_main_chain` with no validation-suppressing flag, (c) a failed alt block during the swap rolls
  back to the original chain (no partial-apply of an invalid block), and (d) no alt-chain bookkeeping state computed
  from unvalidated alt data (already_generated_coins, difficulty) can leak into consensus before the swap re-checks.
  SURVIVES if any alt-path skip is NOT re-checked at swap, or the swap trusts alt-add validation. Likely maps to
  HN2/A20/A27(c)/A30. Ledger A33.

- **H23 / AA11: CLOSED negative (Cycle 35, Opus-judged) -> ledger A34.** No deep crypto-primitive defect flips a
  consensus accept. Multiexp: only `straus`/`pippenger` are live (`bos_coster_*` dead, grep-confirmed); all
  adversarial edges (zero/identity/duplicate/empty/non-reduced scalar) handled; BP+ accept = `MSM==identity`
  (`bulletproofs_plus.cc`:1097) over `scalarmult8`-cleared prime-order points + canonical scalars + a LOCAL random
  batch weight (`skGen()`) so it can't be forced to identity without DL; CLSAG accept = `c_last==sig.c1` over
  sc_check'd scalars (A29). Field/encoding: `ge_frombytes_vartime` rejects non-canonical `y>=p` + validates curve/
  sign (`crypto-ops.c`:1362-1367); `fe_tobytes` always reduces; balance equality is on canonical re-serialized
  bytes (injective). Hash-to-point cofactor-clears (x8 -> prime-order); `H` is a fixed constant; KI prime-order
  enforced separately (A6). The lone absence (no prime-order check on `outPk.mask`/`pseudoOuts` in the balance eqn)
  = the known H1/A2/A5 value-free-torsion result: value lives in the prime-order H-direction, torsion is orthogonal
  (zero H-coeff), so it cannot fake value conservation. NON-inflation notes: unmasked hash-to-curve top bits (x8'd,
  keccak input), CLSAG ring keys not x8'd (DB-sourced A28 + A19 binding), non-constant-time equalKeys (timing only).
  NO vector. [original promotion record:] Deep primitive correctness (multiexp / field-group / hash-to-point),
  underpins I5/I6/I2. **Inflation reduction:** a defect in a low-level primitive could let a FALSE range or balance
  proof verify (out-of-range amount minted, or unbalanced commitments accepted) or produce a key-image collision
  (double-spend), bypassing the protocol-level soundness that assumes correct group arithmetic. **Disagreement-pair /
  kill criteria:** H23 KILLED iff (a) every multiexp used in consensus verify handles adversarial edge inputs
  (zero/identity/dup/non-reduced) without producing a wrong-but-accepted result, (b) the verifier acceptance is an
  equality against identity/expected over points forced into the prime-order subgroup with canonical scalars, (c)
  point/field encoding on the accept path is canonical+injective (no non-canonical acceptance, no collision), and
  (d) hash-to-point outputs are cofactor-cleared and key-image subgroup is separately enforced. SURVIVES if any
  primitive defect on the accept path could flip an accept toward inflation/double-spend. Likely a thin clean
  negative (vendored, version-constant, upstream-tested). Maps to A2/A5/A6/A13/A14/A19/A28/A31. Ledger A34.

- **H24 / AA19a: CLOSED-CONFIRMED (Cycle 37, Opus-authored computation) -> ledger A35.** Phase-4 empirical
  validation: an INDEPENDENT pure-Python ed25519 (`experiments/aa19a-torsion/torsion_vs_value.py`) re-derives the
  reasoning-only torsion-value-free close (A2/A5/A34) as a COMPUTED result. 18/18 predicted outcomes confirmed,
  NOT a refutation -> no live bug; the close hardens from "reasoned safe" to "computed safe." Findings: (i) `rct::H`
  (const `8b655970…1f94`) decodes on-curve, re-encodes byte-identical, is prime-order (`l*H==O`); (ii) a genuine
  order-8 torsion `T=l*R` built self-verifyingly (no memorized hex): `8T==O`, `4T!=O`, `l*T!=O` (confirms `l≡5 mod 8`);
  (iii) the EXACT consensus balance test (`addKeys` sum -> `ge_p3_tobytes` byte-equality): honest tx PASSES;
  uncancelled torsion -> byte INEQUALITY -> REJECT (no free value); cancelled torsion -> PASSES but prime-order value
  bit-identical (zero value added); (iv) `scalarmult8` clears torsion `8*(C+T)==8*C` (range-proof input torsion-blind);
  (v) ZERO DOF in the H-coefficient: under torsion addition the wire bytes change but `prime_part` (value) is unchanged
  and the entire delta lives in `G_8` (CRT decomposition `G=G_l×G_8` exact; value and torsion never trade).
  **Promotion record:** the single most load-bearing close and the one intentional check-absence (no prime-order check
  on RingCT commitments). **Win condition of this phase** = a computed refutation (uncancelled torsion passing, or
  `prime_part` shifting) -> none found. **Kill criteria:** H24 KILLED iff the harness reproduces the consensus
  byte-equality balance test AND shows torsion cannot create/shift/hide value across the balance sum vs the BP+
  scalarmult8 aggregation -> all confirmed. FIDELITY CAVEAT: re-implements the consensus ARITHMETIC, not the real
  binaries; faithful linked-verifier confirmation = Track B (build-gated, BLOCKERS.md 2026-06-06b). Maps to A2/A5/A34.
  Ledger A35.

- **H25 / AA19b: CLOSED-CONFIRMED (Cycle 38, Opus-authored computation) -> ledger A36.** Phase-4 empirical
  validation of A29 (CLSAG scalar canonicality). An independent structurally-faithful pure-Python CLSAG sign+verify
  (`experiments/aa19b-clsag-scalar/clsag_scalar.py`) computes the three A29 claims: 14/14 predictions confirmed, NOT a
  refutation -> no live bug. (control) honest signature verifies (`c==c1`), all scalars sc_check-canonical. (1) the
  `s->s+l` malleability is REAL: `s·G==(s+l)·G` and `s·Hp(P)==(s+l)·Hp(P)` (both base points prime-order), so the
  `s_0+l` forgery verifies when sc_check is disabled. (2) sc_check is the exact gate: `s+l>=l` fails sc_check; full
  verify rejects the `s_0+l` (and `c1+l`) forgery before the loop. (3) key-image independence: a 2nd independent honest
  signature verifies with a different (`c1`,`s`) but the SAME `I` (both spends dedupe to one `k_image`); `I=x·Hp(P_pi)`
  exactly, fixed by the spend key not any scalar; flipping any `s_i` to another canonical value breaks verify while `I`
  is untouched -> no malleable 2nd signature, no second key image. **Promotion record:** re-validates A29 by computation
  (vs the original reading of `rctSigs.cpp`:884-983 + `crypto-ops.c`:3822). **Win condition** = a computed refutation
  (s+l passing WITH the gate, or a scalar altering `I`, or a malleable 2nd sig) -> none found. **Kill criteria:** H25
  KILLED iff the harness reproduces the CLSAG verify + sc_check gate AND shows scalar malleability cannot survive verify
  nor alter the key image -> all confirmed. FIDELITY CAVEAT: reproduces the consensus arithmetic + sc_check gate
  faithfully but uses sha256 (not Monero keccak) for the transcript - the claims are algebraic, not exact challenge
  values; byte-faithful linked-verifier confirmation = Track B (build-gated, BLOCKERS.md 2026-06-06b). Maps to A29.
  Ledger A36.

- **H26 / AA19c: CLOSED-CONFIRMED (Cycle 39, Opus-authored computation) -> ledger A37.** Phase-4 empirical
  validation of A23 (key-image encoding canonical) + A24 (deserialization canonical-strict). An independent pure-Python
  point-decode + varint + tx-(de)serialize (`experiments/aa19c-canonical-encode/canonical_encode.py`) computes both:
  15/15 predictions confirmed, NOT a refutation -> no live bug. (1) point encoding bijective on the canonical set; all
  19 non-canonical `y in [p,p+18]` REJECTED; a lax decoder maps the twin `y+p` to the same point, proving the `y>=p`
  reject is the gate against two-encodings-one-point; `x==0`-with-sign REJECTED. (2) minimal varints round-trip; every
  overlong varint REJECTED (`byte==0 && shift!=0`); trailing bytes REJECTED (EOF). (3) two-blobs-one-txid impossible:
  every accepted blob is a round-trip fixpoint (= its object's unique canonical form), distinct objects give distinct
  txids (injective), and all non-canonical alternates (overlong varint / non-canonical point / trailing byte) are
  rejected at parse so never join the accepted set. **Promotion record:** re-validates A23/A24 by computation (vs the
  original reading of `crypto-ops.c`:1362-1366/:1415-1416, `varint.h`:107, `serialization.h`:361). **Win condition** =
  a computed refutation (non-canonical accepted, or two accepted blobs -> one object) -> none found. **Kill criteria:**
  H26 KILLED iff the harness reproduces the strict decode + parse AND shows the encoding is canonical+injective so no
  malleability/double-encoding survives -> all confirmed. FIDELITY CAVEAT: reproduces the encoding/parse arithmetic +
  gates but uses sha256 (not Monero keccak) for txid - the claim is about the serialization injectivity, holding up to
  a hash collision; byte-faithful linked-parser confirmation = Track B (build-gated, BLOCKERS.md 2026-06-06b). Maps to
  A23/A24. Ledger A37.

- **H27 / AA19d: CLOSED-CONFIRMED (REDUCED-FORM) (Cycle 40, Opus-authored computation) -> ledger A38.** Phase-4
  empirical validation of A13/A14, batch-combination layer only (faithful per-proof BP+ verify = Track B, build-gated).
  An independent pure-Python sweep (`experiments/aa19d-bpp-batch/bpp_batch.py`) computes the random-weight/Schwartz-
  Zippel soundness: 9/9 predictions over 200k weight draws/sweep, NOT a refutation -> no live bug. Exact reduction:
  each per-proof element `E_j=e_j·G` in the prime-order subgroup, so `sum_j weight_j·E_j==identity` is exactly
  `sum_j weight_j·e_j≡0 (mod l)` (verified group<=>scalar on real ed25519). (control) valid batch always accepts;
  (1) lone invalid, (2) two fixed-error masking, (5) full random-invalid all give ZERO false-accepts over 200k random
  `skGen()` draws (bound `<=1/l`); (3) COUNTERFACTUAL: a predictable weight=1 lets `[a,-a]` cancel (false-accept) but
  the real random weights never mask the same errors -> the local random `skGen()` is the load-bearing defense;
  (4) the masking error `e_2=-a·w1/w2` is verify-time-determined (5 draws -> 5 distinct values), so masking needs a
  discrete-log target chosen after the weights, impossible since the proof is committed first. **Promotion record:**
  re-validates A13/A14 (`bulletproofs_plus.cc`:922/1097, V-binding :841) by computation. **Win condition** = a computed
  refutation (random-weight batch masking an invalid proof) -> none found. **Kill criteria:** H27 KILLED iff the sweep
  reproduces the random-weight batch AND shows an invalid proof cannot be masked except with prob `<=1/l` -> confirmed.
  SCOPE/FIDELITY CAVEAT: REDUCED-FORM (random weight + SZ via the exact prime-order scalar reduction), NOT a faithful
  per-proof BP+ verify; faithful `bulletproof_plus_VERIFY` = Track B (build-gated); the V-binding half of A13 is
  read-confirmed, not re-computed. Maps to A13/A14. Ledger A38.

- **H28 / AA19e: CLOSED-CONFIRMED (Cycle 41, Opus-authored computation) -> ledger A39.** Phase-4 empirical
  validation of A34's multiexp/field portion (LAST AA19 item, lowest yield). Three INDEPENDENT multi-scalar-mult
  algorithms - naive, Straus (bitwise simultaneous), Pippenger (bucket c=4) - in
  `experiments/aa19e-multiexp-edge/multiexp_edge.py` agree on every adversarial edge: 11/11 predictions, NOT a
  refutation -> no live bug. (a) empty->identity; (b) zero scalar->skipped; (c) identity point->identity; (d) duplicate
  ->`(s1+s2)*P`; (e) non-reduced scalar `(s0+l)*P==s0*P` (prime-order absorbs `+l`), all 3 reduce identically;
  (f) random batch n=12 agree; (g) MSM==identity faithful: crafted zero-sum->identity->ACCEPT, any perturbation->
  non-identity->REJECT (no algorithm-specific wrong-accept can flip a BP+/CLSAG accept); (h) field decode rejects
  non-canonical `y>=p`. **Promotion record:** re-validates A34's multiexp/field half (`multiexp.cc` straus/pippenger,
  `bulletproofs_plus.cc`:1097) by computation. **Win condition** = a computed refutation (algos disagree, or
  identity-test wrong-accept) -> none found. **Kill criteria:** H28 KILLED iff three independent multiexps agree on all
  edges AND the identity accept-test is faithful AND non-canonical decode rejected -> all confirmed. FIDELITY CAVEAT:
  multiexp ALGEBRA/edge re-implementation; byte-faithful ref10 `multiexp.cc` confirmation = Track B (build-gated). Maps
  to A34. Ledger A39. **AA19a-e empirical track now COMPLETE (A35-A39).**

- **H29 / AA22: CLOSED negative (Cycle 42, Opus-judged over 2 Sonnet sweeps) -> ledger A40.** First in-charter
  CONTINUATION cycle (static, not pure-Python). Question: does ANY consensus size/weight/fee decision use the RAW wire
  blob length while validation/hash use the canonical parsed tx (the HN3/A24 residual), letting a padded blob create a
  weight/fee divergence -> inflation? **No vector.** Every consensus weight is either STRICT-parsed (raw==canonical,
  trailing bytes rejected by A24/A37) or CANONICALLY recomputed (zero-arg `get_transaction_weight` /
  `get_pruned_transaction_weight` / `get_object_blobsize`); the lax `_base_from_blob` path never sets `blob_size` so it
  always recomputes canonically. Under-counting a weight is impossible (trailing bytes only add length; lax recomputes
  canonical) and the block-reward penalty is deflationary-only (larger weight -> smaller reward or reject, never mint).
  The one raw-length consensus comparison (`check_incoming_block_size` `cryptonote_core.cpp`:1490) is a conservative
  pre-parse sanity bound that can only false-reject (and the padded block fails the strict block parse anyway). The
  fee/weight check is relay-only (`kept_by_block` bypass), not consensus. **Promotion record:** targets the exact
  "future raw-length dependency" smell HN3 left open. **Disagreement-pair/kill:** H29 KILLED iff every consensus
  weight/size rides the strict-parse gate or recomputes canonically AND under-counting cannot dodge the cap -> all
  confirmed; SURVIVES if a raw blob length that can exceed canonical reaches a consensus accept in an under-counting
  (inflationary) direction -> none. Opus directly verified the 2 residuals both sweeps left unresolved (block parse is
  strict `::serialization::serialize`; block parse doesn't set miner_tx.blob_size). REGRESSION-WATCH: the relay-tx pool
  weight (`cryptonote_core.cpp`:806) is canonical-valued only because the relay parse is strict; relaxing it would make
  raw>canonical (deflationary but split-risky). Maps to A24/A18/A31/HN3. Ledger A40.

- **H30 / AA23: CLOSED negative (Cycle 43, Opus-judged over 2 Sonnet sweeps) -> ledger A41.** Question: can the
  miner-tx `extra` field, merge-mining, or the mining nonce influence MONEY (coinbase reward/emission/balance) rather
  than only PoW/identity, or fork consensus via differently-parsed extra (concrete delta: `2eed71e57` off-by-one in
  `add_extra_nonce_to_tx_extra`)? **No vector.** (1) every `tx.extra`/`miner_tx.extra` consumer on the consensus path
  feeds IDENTITY (tx pubkeys -> output ownership) or PoW or is ignored - ZERO money consumers; (2) `validate_miner_
  transaction` reads nothing from extra (reward from `vout` amounts + `get_block_reward(weight, already_generated_coins,
  version)`); (3) extra is `std::vector<uint8_t>` serialized opaquely via `FIELD(extra)` so the tx/block hash is over
  the RAW bytes (no re-parsed tags -> no parse-driven split), and `parse_tx_extra` is never called in block/tx
  validation (malformed extra ignored, can't gate acceptance); (4) the merge-mining tag is never verified in consensus
  (write-only on the RPC template path) - it affects only the miner_tx hash -> PoW; (5) the `2eed71e57` delta is a
  construction-side helper (22 callers, all build/test, zero consensus), the nonce feeds PoW/wallet not money, even the
  pre-fix bug was a wallet-parse issue. **Promotion record:** deepens A17 concretely + covers merge-mining/nonce + the
  recent delta. **Disagreement-pair/kill:** H30 KILLED iff no extra-derived value reaches reward/emission/balance AND
  extra cannot fork consensus into a money divergence -> confirmed; SURVIVES if any MM/nonce/extra value reaches money
  -> none. Opus directly verified the opaqueness point (FIELD(extra) over raw byte-vector -> hash over raw bytes).
  NON-inflation: `MAX_TX_EXTRA_SIZE` bypassed for `kept_by_block` (benign: extra opaque + deflationary weight). Maps to
  A17/A18/A31. Ledger A41.

- **H31 / AA18: CLOSED negative (Cycle 44, Opus-judged over 2 Sonnet sweeps) -> ledger A42.** Question: do coinbase /
  miner-tx STRUCTURAL edges (output TYPE, count, unlock_time, version/RingCT-null) route around the cleartext-output
  accounting or the A18 total bound -> inflation? **No vector.** (1) every output's value is in the outer `tx_out.amount`
  (4 txout_target_v variants carry zero independent value fields) and is summed type-independently (`money_in_use` loop
  `blockchain.cpp`:1383-1385); (2) `check_outs_overflow` per-step guard prevents a multi-output wrap undercount;
  (3) RingCT/committed coinbase outputs forbidden (`RCTTypeNull` required HF12+, serializer empties outPk/ecdhInfo);
  (4) no real spending input (`vin==1` + `txin_gen`; check_tx_inputs never run on miner_tx); (5) output types
  whitelisted (HF16 = `txout_to_tagged_key` only; script/scripthash unreachable); (6) `unlock_time` exact `==height+60`,
  reward exact `==` at HF13+; (7) no vout.size() cap but the sum is exactly bounded (benign). **Promotion record:**
  completes A18/B1 for the structural surface (the extra sub-edge is A41). **Disagreement-pair/kill:** H31 KILLED iff no
  coinbase output type carries value outside `tx_out.amount` AND no overflow/RingCT/spending-input/short-unlock edge
  routes around the exact bound -> all confirmed; SURVIVES if any structural edge mints. HISTORICAL-only non-vector:
  HF<12 version=2 non-null-RCT skip is dead on mainnet (HF16 pin, checkpoint-pinned A20). Maps to A18/B1/B2/A41. Ledger A42.

- **H32 / AA16: CLOSED negative (Cycle 45, Opus-judged over 2 double-cover Sonnet sweeps) -> ledger A43.** Completeness
  question: does EVERY consensus-feeding decode path funnel through strict parse OR match HN3's uniform-lax split-safe
  argument? **Yes - breadth is complete.** Double-covered by 2 differently-framed sweeps (by network/RPC handler + by
  parse-call-site, with grep-count reconciliation). Every class-A (new consensus ingest) path uses the STRICT
  EOF-checked parser before the tx/block mutates consensus state (new tx -> handle_incoming_tx STRICT -> add_tx; new
  block -> parse_and_validate_block_from_blob STRICT -> handle_block_to_main_chain). The 3 class-A LAX paths are
  NON-GATING (scan-table prefetch 5088; pruned-sync supplement 122, unreachable at tip + txid bound to block tx_hashes;
  alt-weight 2111, re-validated at swap). LAX is confined to re-parse of already-accepted data (txpool/DB) and
  pruned-HISTORICAL sync (gated by A20); at the tip everything is full + STRICT-parsed. No hand-rolled binary_archive
  bypass or JSON path ingests a consensus tx/block (RPC is hex-blob -> STRICT parse). **Promotion record:** completeness
  check pairing with AA22 (A40); extends A24/A25/HN3 to the full entry-point surface. **Disagreement-pair/kill:** H32
  KILLED iff every consensus-feeding path is strict-before-commit or non-gating-lax-bound-by-strict-hash -> confirmed;
  SURVIVES if a lax path gates admission split-unsafely or an unmapped/bypass path reaches consensus state. Opus closed
  the flagged residual (binary_archive-direct + JSON: no top-level bypass). Maps to A24/A25/HN3/A40/A20. Ledger A43.

- **H33 / M3: CLOSED negative (Cycle 46, Opus-run + Opus-judged) -> ledger A44.** Differential vs current master
  (advance-the-pin mode) - the only present-day-bug finder. An authorized benign `git fetch origin master` (read-only
  source fetch, NOT live Monero P2P) shows the pin `101e60713` (2026-06-05) is 7 commits behind master `8e3e85fda`
  (2026-06-06). **All 7 are non-consensus:** DNS UB fix, p2p connection-shutdown ordering, idempotent stop, fish shell
  completions, tests - touching only `contrib/epee/include/net`, `src/p2p`, `tests/unit_tests`, `utils/fish`. Full-diff
  consensus-keyword scan = ZERO hits (no rctSigs/bulletproofs/balance/reward/key-image/parse file touched). So the pin
  is consensus-EQUIVALENT to current master; no post-pin inflation regression. **Disagreement-pair/kill:** H33 KILLED
  iff no post-pin commit modifies a consensus/inflation file with a regression -> confirmed (file-list + keyword oracle
  dispositive). NEW point-in-time result (two-pin discipline: pin 101e60713, master 8e3e85fda). Pin-advance = human
  decision (BLOCKERS.md 2026-06-06c, default KEEP). Forward-looking: M3 is the natural re-run angle as master accrues
  commits. Maps to the whole consensus surface (A1-A43). Ledger A44.

- **H34 / AA20: CLOSED negative (Cycle 47, Opus-judged composition pass) -> ledger A45.** Spec-vs-code composition
  differential: does the COMBINATION of balance + range + CLSAG (+ emission + integrity), as implemented, match the
  MRL-0005 / Zero-to-Monero conservation theorem with no unmapped seam? **Yes - composition is complete.** The theorem
  decomposes into 7 clauses (C1 range, C2 input-amount-binding, C3 balance, C4 value-isolation, C5 no-replay, C6
  integrity, C7 emission), each mapping to >=1 pinned A-number (C1=A13/A14/A38/A15/A5; C2=A19/A28/A21; C3=A6/A31/A35;
  C4=A2/A5/A35; C5=A6/A29/A30/A33; C6=A1/A24/A25/A43/A16/A23/A37/A40/A41/A42; C7=A18/B1/B2/A42/A31). The one subtle
  seam - range proof is on OUTPUTS only, not pseudoOuts - is covered: pseudoOuts are bound by C2 to real outputs that
  were range-proven at creation (inductive base). No unmapped clause. **Promotion record:** the holistic composition
  check the reserve listed; turned out to be covered piecewise, so this pins the assurance MAP rather than finding a
  fresh vector. **Disagreement-pair/kill:** H34 KILLED iff every conservation-theorem clause maps to a pinned result ->
  confirmed; SURVIVES if a clause is unmapped (a composition seam) -> none. This is an ASSURANCE consolidation. Maps to
  the whole ledger A1-A44. Ledger A45. NOTE: with AA20 closed, the in-charter frontier is EXHAUSTED (remaining reserves
  AA24/25/26/27 are assurance re-walks, M2 build-blocked; BLOCKERS.md 2026-06-06d scope decision).

- **H35 / Track B: ACTIVE (promoted Cycle-48 setup, human steer 2026-06-06e).** Faithful-binary confirmation of the
  Phase-4 pure-Python results (A35-A39): build + link the REAL monero ringct verifier and feed it the EXACT adversarial
  inputs the `fixtures/aa19*.json` encode, asserting the real verifier's accept/reject matches each Python prediction.
  **Win condition:** a DISAGREEMENT between the standalone re-implementation and the real binary on any adversarial
  input (would mean either the Python model OR the real code mishandles torsion / s+l / non-canonical encoding -> a
  potential live bug). **Expected:** agreement (hardens A35-A39 from "computed safe" to "faithful-binary safe").
  **B1 [UNBLOCKED, this loop, WRITE-ONLY]:** in `experiments/trackB/` write a standalone C++ driver that #includes the
  real ringct headers and calls `rct::verRctSemanticsSimple` / `bulletproof_plus_VERIFY` / `verRctCLSAGSimple` on the
  fixtures; adapt the JSON fixtures to C++ test vectors; write `BUILD-RUNBOOK.md` (exact cmake-install + configure +
  compile/link/run commands + the expected per-input verdict). NO compile in the loop (charter). **B2 [BLOCKED,
  human-run]:** cmake install + build + run the driver; record the faithful-binary result (ledger A46+). Disagreement-
  pair/kill: H35 stays open until the real verifier has run the fixtures; KILLED-clean iff every fixture's real verdict
  matches the Python prediction. Maps to A35-A39 (empirical) + A13/A14/A19/A29/A34. Build = BLOCKERS 2026-06-06b/e.

Parked: AA13 (difficulty/timestamp - chain-stability, not mint-from-nothing). Promote each to a full hypothesis
entry with disagreement-pair + kill criteria when its cycle starts.

---

**H41 / AA28+AA38+AA35 (Phase 6, DB-faithfulness cluster): CLOSED negative (Cycle 48, Opus-judged) -> ledger A46.**
- **Invariant / shape:** the LMDB persistence layer is the one load-bearing surface A1-A45 only ASSUMED, not audited
  (A28 trusts DB-sourced pairs at *verify* time). Three write-side inflation shapes: (AA28) a block side-effect commits
  without its counterpart - supply counter `already_generated_coins` without the matching outputs/spent-KIs, or vice
  versa, after a mid-commit exception/crash; (AA35) a duplicate tx within a block double-inserts its outputs into the
  output index = extra spendable money (a path KI-uniqueness does not guard); (AA38) a stored tx/block rehydrates to a
  different consensus object than was validated (re-serialization or codec drift).
- **Disagreement pair:** validated-object (what `check_tx_inputs`/balance verified) vs stored-and-re-read-object (what
  later ring-resolution / supply-accounting / spend-check consumes from the DB).
- **Consensus-reachability:** YES - block commit is on the main-chain accept path (`handle_block_to_main_chain` ->
  `m_db->add_block`); the stored objects are the consensus source for all later validation.
- **Verdict (Opus, over 3 Sonnet sweeps, double-covered atomicity):** CLEAN NEGATIVE. (AA28) block commit is ONE LMDB
  write txn; `bi_coins` is in the SAME txn as outputs+KIs; mid-block throw aborts the whole txn (copy-on-write
  all-or-nothing) -> resolves seed B6. (AA35) within-block dup blocked by 3 independent DB-layer throws (TX_EXISTS,
  KEY_IMAGE_EXISTS, MDB_KEYEXIST on tx_outputs), each aborting the atomic txn -> resolves seed B5. (AA38) blocks+miner_tx
  stored re-serialized, normal txs original bytes, read-back trusted; SAFE because it reduces to the canonical-strict +
  injective parse->serialize bijection A24/A37 (migrate_1_2 memcmp guard corroborates).
- **Kill criteria (met):** no side-effect committed outside the block txn; no intermediate commit; supply-counter in-txn
  with outputs/KIs; dup-tx double-insert provably aborted; stored round-trip byte-faithful for accepted objects. A
  traced partial-commit, double-insert, or store/re-read meaning-change would have promoted to a live bug.
- **Residuals (none inflation):** AA38 leans on the GENERAL parse->serialize bijection (A37 = sample; mitigated by A24
  reject-at-parse + live memcmp guard); HN7 = in-RAM HardFork skew on commit-failure (fault-induced, hf-independent
  invariants + checkpoint-pinned boundaries -> non-inflation, regression-watch); MDB_MAPASYNC torn-write = loss not mint.
- Maps to A46; extends A28 (read-side -> write-side); resolves invariant-map B5 + B6.

---

**H42 / AA29 (Phase 6, worker-failure aggregation): CLOSED negative (Cycle 49, Opus-judged) -> ledger A47.**
- **Invariant / shape (I1/I5/I6):** per-tx/per-proof consensus verification (range proof, CLSAG/MLSAG, v1 ring sigs)
  is parallelized across a thread pool. Inflation shape: a worker's silent failure - a default-`true` result slot, a
  swallowed exception, an early-exit, or a reduction that skips a slot - lets a bad range-proof/signature ride into an
  ACCEPTED block. Classic fail-open bug-magnet sitting below the broad A26/A30 non-determinism pass.
- **Disagreement pair:** the per-proof verdict computed on a worker thread vs the block-level accept/reject reduction
  that consumes it (does every worker failure reach the verdict?).
- **Consensus-reachability:** YES - `ver_non_input_consensus`/`ver_input_proofs_rings` -> `verRctSemanticsSimple` /
  `verRctNonSemanticsSimple` run on the mempool-accept AND block-add paths.
- **Verdict (Opus, over 2 differently-framed Sonnet sweeps):** CLEAN NEGATIVE, FAIL-CLOSED everywhere. (1) every
  results container defaults to `false` (`rctSigs.cpp`:1299/1394/1501) so an unwritten slot = failed proof; (2) the
  reduction is a strict AND (`if(!waiter.wait()) return false;` then any-false-rejects); (3) threadpool exceptions are
  fail-closed two ways - worker path `set_error()` -> `wait()` false (`threadpool.cpp`:169-170/131-137), inline-exec
  throw propagates through `submit()` (:88-96, no try/catch) to the function-level catch -> return false; (4) legacy v1
  ring sigs use `atomic_flag fail_occurred` + `return !test_and_set()`.
- **Kill criteria (met):** no result container inits to accept; no reduction skips a slot; no exception path yields
  accept. A single default-`true` container or a swallowed-exception-with-accept would have promoted to a live bug.
- **Residuals (none inflation):** (a) the result is CONDITIONAL on the per-proof verifiers returning false on bad input
  - separately closed (A19/A29 CLSAG/MLSAG, A13/A14/A34/A38 range/BP+); AA29 closes only the AGGREGATION. (b)
  `output_scan_worker` swallows its own `catch(...)` but is fail-closed via the `check_tx_input` per-element DB fallback
  (skips a cache only, never accepts). (c) non-std throw -> threadpool deadlock (DoS, not fail-open); no trigger path
  (all path throws are `std::runtime_error`).
- Maps to A47; strengthens I1/I5/I6 (the parallel aggregation around the sound per-proof verifiers is fail-closed).

---

**H43 / M4 (Phase 6, small-model conservation checker): CLOSED PASS (Cycle 50, Opus-authored model) -> ledger A48.**
- **Nature:** an audit SELF-CHECK / negative control, NOT a fresh-vector hunt. Tests whether the ledger's "load-bearing"
  claims are real: a check is load-bearing only if removing it lets money be created.
- **Method:** pure-Python finite model of RingCT conservation over the group `Z_L x Z_8` (prime-order coord + order-8
  torsion; `l*g==O` iff torsion==0, reproducing the I2 subgroup test; value lives only in the H-coefficient so torsion
  is value-free). net_inflation accumulator with a ground-truth `consumed_oids` set (so a double-spent output's value
  counts once). 8 attacks, each violating exactly ONE consensus check; each run full-set vs that-check-dropped.
- **Result (PASS, exit 0):** all 8 checks NECESSARY (drop -> inflation counterexample: balance+50, range+L,
  ki_subgroup/ki_unique/atomic_commit double-spend+100, input_real+900, coinbase+5000, canonical+500) AND the FULL
  check-set admits ZERO inflation across all 8 attacks. Validates A6/A7/A13/A14/A18/A19/A24/A28/A30/A31/A34/A37/A46.
- **Win/kill (neither fired):** WIN = an inflation surviving the full set (invariant set insufficient) -> none; a dropped
  check with no counterexample (redundant assumption) -> none after the metric fix.
- **The control bit (methodological finding):** the first conservation metric counted input value by live output-lookup
  and so MISSED double-spend inflation (3 checks falsely non-necessary); fixed with `consumed_oids` ground truth - the
  negative control caught a flaw in ITSELF before certifying, which is the control working.
- **Residual:** the model is an ABSTRACTION - it proves the modelled invariant set is necessary+sufficient FOR THE MODEL,
  not that Monero's code implements each invariant correctly (that is A1-A47 + Track B). Complements Track B, not a
  replacement. Not modelled: HF-routing (A32), fee/overflow detail (A31/B3), reorg (A33) - covered by their own entries.
- Maps to A48; `experiments/M4-conservation-model/` + `fixtures/M4-conservation-model.json`.

---

**H44 / M6 (Phase 6, blind red-team): CLOSED negative (Cycle 51, Opus-judged diff) -> ledger A49.**
- **Nature:** anti-anchor self-check. The whole audit is one reasoning lineage; this spawns TWO independent clean-context
  subagents (given ONLY charter + pin + DISCLOSURE.md, STARVED of FINDINGS/ledger/attack-angles) to enumerate inflation
  angles from scratch, then Opus diffs against A1-A48 to surface any blind spot.
- **Method:** 2 blind Sonnet red-teamers, different vantages (crypto/proof-system; consensus/accounting), ~34 angles
  total. Opus novelty-diff against every A-number + HN-note.
- **Verdict:** ZERO genuinely novel angles. Crypto vantage all maps to A2/A5/A13/A14/A19/A24/A28/A29/A34/A35 (the
  torsion-in-balance angles they rated "high" are the project's most-audited surface); consensus vantage all maps to
  A8/A16/A18/A20/A30/A31/A33/A41/A43/A46 + HN1/HN2/HN6. Notably the consensus red-team INDEPENDENTLY re-derived the
  Cycle-48 dup-txid result (A46). Two crypto angles rated "high" (CLSAG-D subgroup, INV_EIGHT round-trip) are red-teamer
  ERRORS - both resolved by scalarmult8 cofactor-clearing (8·T=O; 8·INV_EIGHT≡1 mod l); documented in A49 so they're not
  re-raised.
- **Kill/win (neither):** WIN = a fresh-eyes in-charter angle not in A1-A48 -> none across 2 vantages.
- **Actionable residual:** consensus #5 maps to invariant-map **B4** (legacy/cleartext v1 input-amount summation), still a
  `?` seed cell. NOT a live vector (checkpoint-gated historical, A16, not tip-reachable) but the ONE unclosed cell -
  queued for a low-yield assurance close. Also crypto #5 (sig.I == txin.k_image equality) - covered by A19/A29/I2, a
  1-line confirm would retire it. Anti-anchor scope = 2 vantages; a P2P/economic vantage was not run this cycle.
- Maps to A49; strengthens confidence that the frontier coverage matches an independent enumeration.

---

**H45 / M7 (Phase 6, periodic master-differential watcher): ESTABLISHED, baseline tick clean (Cycle 52).**
- **Nature:** an ongoing MODE, not a one-shot hypothesis - the steady-state present-day-bug finder. Each fire does a
  benign `git -C monero fetch origin master` (a git-remote read, NOT live Monero P2P - same authorization as M3/A44),
  compares the master tip to the last-known, and opens a FULL differential cycle ONLY if new commits touch consensus
  paths; else logs "no consensus delta" and skips.
- **Cycle-52 tick:** master tip == `8e3e85fda0ee`, 0 new commits since the last-known tip (A44/Cycle 46). NO consensus
  delta -> no differential cycle. Baseline established; pin `101e60713` remains consensus-equivalent to current master
  (A44). Re-run on later fires as master accrues commits.

---

**H46 / B4-close (Phase 6, last open seed cell; surfaced by M6/A49): CLOSED negative (Cycle 52) -> ledger A50.**
- **Invariant (B4):** legacy/non-RingCT (cleartext v1) input amounts summed correctly, no overflow, cannot bypass the
  RingCT balance.
- **Verdict (Opus over 1 Sonnet completeness sweep):** CLEAN NEGATIVE. (1) v1 plaintext balance is v1-gated and strict
  (`amount_in <= amount_out` -> reject, `cryptonote_core.cpp`:877-890); (2) both input & output sums overflow-guarded
  before the version branch (`check_inputs_overflow`/`check_outs_overflow` wrapping-add); (3) for v2 the plaintext branch
  is skipped, so a cleartext input amount cannot bypass the commitment-space RingCT balance; (4) a new v1 tx is rejected
  at the tip (`min_tx_version=2` for hf>=6, tip HF16, `blockchain.cpp`:3444); the only v1 exception (`n_unmixable>0`)
  needs legacy pre-RCT outputs that no longer exist.
- **Residual HN8 (non-inflation):** unlike outputs, a v2 input's cleartext `txin_to_key.amount` is not zero-enforced -
  dead-weight field, never compared in a value-gating way; zero inflation effect.
- Maps to A50; resolves invariant-map B4 - **ALL invariant cells (I1-I8, B1-B6) are now confirmed; no seeds remain.**

---

**H37 / AA24 (Phase-5 assurance re-walk): CLOSED negative (Cycle 54) -> ledger A51.**
- **Nature:** belt-and-suspenders re-walk of the checkpoint/compiled-hash fast-path (A8/A11/A20/A30); expected no fresh
  vector. Question: can any `fast_check`/PER_BLOCK_CHECKPOINT consensus suppression fire for an attacker-controlled novel
  tip block?
- **Verdict (Opus over 1 Sonnet completeness sweep):** NO fresh vector. All 5 `fast_check` sites + 7 PER_BLOCK_CHECKPOINT
  regions enumerated; the 3 consensus suppressions (PoW, ver_non_input_consensus, check_tx_inputs) share one gate
  (`fast_check=true`) that requires the block hash to match a compiled `blocks.dat` hash-of-hashes entry -> a novel block
  full-validates. Coinbase reward cap + DB KI-dedup run unconditionally even in the fast zone. The one height-only gate
  (S4) is pool-admission-only (kept_by_block), backstopped by block-add re-validation + null verID cache + startup flush.
- Maps to A51; confirms A8/A11/A20/A30; cross-confirmed by M6/A49 (consensus #4). Regression-watch carried (A20/A33).

---

**H38 / AA25 (Phase-5 assurance re-walk; folds AA32 + AA30): CLOSED negative (Cycle 55) -> ledger A52.**
- **Nature:** re-walk of DB-sourced ring-member integrity across prune/reorg/pop (behind A28/A33). Inflation question:
  can a pop/reorg/prune leave the output index so a ring member resolves to a WRONG output (fabricated input value), or
  desync the spent-KI set vs outputs (double-spend)?
- **Verdict (Opus over 2 differently-framed Sonnet sweeps, both converged):** CLEAN NEGATIVE. Ring resolution is by
  EXACT (amount, amount_index) dupsort key (`get_output_key` MDB_GET_BOTH), and indices are never renumbered -> a desync
  can only ever yield a MISSING index (OUTPUT_DNE -> verify reject, fail-closed), never wrong data at a valid index. The
  12 add `mdb_cursor_put` ops each have an exact inverse remove (12/12 gridded); pop runs under one atomic LMDB txn
  (ties A46); removal is correct LIFO (and order-independent given exact-key removal); prune (`--prune-blockchain`) touches
  only `txs_prunable` witness data, never the output-resolution tables.
- **Residuals (none inflation):** HN9 (`remove_spent_key` silent MDB_NOTFOUND skip -> deflationary, blocks a spend never
  enables a double-spend); no read-back assert on remove_output (moot: exact-key + add collision self-corrects);
  `prune_outputs` amount_index reuse is the OFFLINE prune-known-spent-data utility (skips amount==0 + decomposed; its stale
  tx_outputs feeds pop + wallet/RPC, not consensus ring resolution) - out of charter.
- Maps to A52; extends A28 across the reorg/prune lifecycle, composes with A33 + A46; folds AA32 (output-index lifecycle)
  + AA30 (txpool restart - moot, output set not txpool metadata is the consensus source).

---

**H39 / AA26 (Phase-5 assurance re-walk): CLOSED negative (Cycle 56) -> ledger A53.**
- **Nature:** re-walk of the consensus error-code taxonomy (A26/A27/HN4/A30). Inflation question: any FAIL-OPEN error
  channel - a consensus check whose error/exception/missing-data nets to ACCEPT instead of REJECT?
- **Verdict (Opus over 1 Sonnet completeness sweep):** NO fail-open channel. ~21 validators/catch sites gridded; every
  accept-path error nets to reject - check_tx_inputs (13 return-false, 0 catches so exceptions propagate to add_new_block's
  reject-catch), handle_block_to_main_chain (2 catches, grep-reconciled, both reject), scan_outputkeys (6 catches all
  reject), check_tx_semantic/outputs/miner-tx all error->false, core entry CATCH_ENTRY_L0(...,false). The 3 return-true
  ACCEPT rows are non-attacker-reachable and reduce to pinned results: PER_BLOCK_CHECKPOINT+kept_by_block is the mempool-
  resubmission overload (A51/A30/HN6), NIC-cache requires post-verify set (A30), output_scan_worker swallow recovers via
  DB re-fetch->OUTPUT_DNE->reject (A47). HN4 (DB-error in KI check) re-confirmed fail-closed (propagates to reject).
- Maps to A53; confirms A26/A27/HN4/A30 + I1/I7; cross-confirmed by M6/A49.

---

**H40 / AA27 (Phase-5 assurance re-walk; LAST): CLOSED negative (Cycle 57) -> ledger A54.**
- **Nature:** re-walk of legacy-tx-type / version-routing exception paths at HF16 (behind A16/A20/A25/A50). Inflation
  question: any version/type routing exception that admits a WEAKER legacy construction at the tip?
- **Verdict (Opus over 1 Sonnet completeness sweep):** NO. The HF16 whitelist admits EXACTLY ONE new-tx construction -
  v2 + RCTTypeBulletproofPlus (the strongest); every weaker/legacy type is rejected by a check_tx_outputs hf-gate (Null/
  Full/Simple by borromean + CLSAG-only gates; Bulletproof by BP gate; Bulletproof2 by CLSAG-only; CLSAG by the v16
  forbid-BP gate; v>=3 by max_tx_version); unknown future types hard-abort (fail-safe). The 2 exception paths are not
  vectors: 2 hash-pinned historical MLSAG txids (a new tx can't match a fixed hash; still fully verified) + the
  n_unmixable v1 path (= B4/A50, still cleartext-balance + overflow + ring checked; the overflow test is correct).
- Maps to A54; confirms A16/A20/A25/A50 + I7; cross-confirmed by M6/A49.
- ** With AA27 closed, all four AA24-27 assurance re-walks (A51-A54) are CLOSED clean; the autonomous in-charter queue is
  COMPLETE. Remaining: human-gated Track B build (H35b/B2) + M2 (needs build) + M7 watch ticks on master advance. **
