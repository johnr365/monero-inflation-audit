# inflation-inspection-plan.md — capstone ranked inspection plan (FCMP++ delta)

**Charter.** Find / responsibly disclose an INFLATION or DOUBLE-SPEND bug in Monero's
FCMP++ release (v0.19.0.0-beta.2.0). Defensive only. This is the synthesis deliverable: a
single ranked list of inspection targets that downstream deep-dive sessions execute.

**Pins.** BASE (diff base / merge-base) = `230de379498039b5ca229ab80d4dd04812bb33cd`.
FORK (FCMP++ target) = `8ed2f782517db08bd6069517b7dcc2959b816e69` (`v0.19.0.0-beta.2.0`).
Off-tree Rust proof crypto: monero-oxide @ `0e438aed` (`$STAGING/monero-oxide`).
Fork worktree for full-file reads: `$STAGING/monero-fcmp`.

**Inputs synthesized.** `diff-base.md` (GATE=GO-WITH-CAVEAT), `component-diff.md`
(per-component delta + cross-component seam roll-up), `interfaces.md` (function-level seams),
`consensus-delta.md` (accept/reject control flow), `invariant-regression.md` (I1–I8 / B1–B6 /
A1–A57 regression matrix), `cross-scheme-spent-set.md` (Target #1 = CLOSED). Plus the
**adversarial verdicts** pass (28 elements re-examined from source: every prior
NEEDS-RE-PROOF/BROKEN given a still-a-concern verdict).

## Ranking function (applied)

`semantic risk = handbook severity of the affected legacy component (index.md heatmap)
× seam-proximity (changes at a legacy↔FCMP++ boundary or a consensus accept/reject decision
rank highest)`. **Delta SIZE scales inspection EFFORT, not rank.** Legacy heatmap (infl/dblsp):
`cryptonote_core` high/high · `ringct` high/med · `crypto` low/med-theft-HIGH ·
`cryptonote_basic` med/low · `blockchain_db` low/med · `serialization`/`hardforks` low.
New surface (`fcmp_pp`, monero-oxide) inherits the severity of the consensus check it
replaces (spend authorization + balance + membership = HIGH).

## How to read this plan

- Targets are split into **ACTIVE** (rank-ordered, the live hunt) and **CLOSED / RESOLVED**
  (recorded with the reason they are off the hunt — do not re-open without new evidence).
- Each ACTIVE target: **component · file/symbol anchor · risk hypothesis · kill criterion ·
  local-only validation method (Phase-A static; Phase-B dynamic only if a build is feasible —
  see `open-questions.md`)**.
- **Adversarial-verdict folding.** Every NEEDS-RE-PROOF element from `invariant-regression.md`
  was independently re-examined against FORK + monero-oxide source. All 28 returned
  **REFUTED / still_a_concern=false** (no enforcing check absent or weakened on a reachable
  consensus path; legacy invariant met by an equivalent-or-stronger replacement). That is a
  *static* refutation. The plan therefore **demotes** these from "open re-proof" to
  **RESIDUAL-VERIFY**: the static argument is dispositive on its own terms, but each rides at
  least one cross-layer (C++↔Rust) binding or an unaudited primitive whose *independent*
  confirmation is the remaining value. Targets are ranked by how much un-refuted surface
  remains, NOT by the old NEEDS-RE-PROOF label.

---

## ACTIVE TARGETS (rank-ordered)

### T2 — Mixed-tx balance / commitment summation across schemes (pseudoOut ↔ C̃ binding)  ★TOP★
- **Rank: HIGH** (ringct infl=HIGH × balance accept seam; the single inflation guard for FCMP++).
- **Component:** `ringct` + `fcmp_pp` + monero-oxide. **Seed: this is plan target #2 = TOP active.**
- **Anchors:** balance `rctSigs.cpp:1438-1442` (`equalKeys(sumPseudoOuts,sumOutpks)`); C̃ split
  `fcmp_pp/fcmp_pp_types.cpp:258-259` (C̃ omitted from proof bytes), `:315` (C̃ re-injected from
  `pseudo_outs`); FFI `monero-oxide/ringct/fcmp++/src/lib.rs:208-216,255-263`
  (`read_partial`→`Input::new`); circuit binding `crypto/fcmps/src/circuit.rs:144-148`
  (`incomplete_add_pub(C̃,c_blind,C)` then `tuple_member_of_list`). Interface seam SEAM-1b ↔
  SEAM-8 ↔ SEAM-4b.
- **Risk hypothesis:** SAL imposes **no** algebraic constraint on C̃ (`sal/mod.rs:339` transcripts
  it only). If the `pseudoOuts` vector the C++ balance check sums is ever a *different* byte
  string from the C̃ fed into `fcmps::Input::new`, an attacker balances the tx with one
  commitment while proving membership of another → unbalanced/forged output value = inflation.
- **Adversarial verdict folded in (I6/A21/A45/B3 = REFUTED):** static trace shows ONE source of
  truth — `rctSigs.cpp:1466-1468` routes `rv.p.pseudoOuts` through `rct2pt` into the same
  `pseudo_outs` slice; `fcmp_pp_types.cpp:315` `memcpy`s that into `C_tilde`; `lib.rs:255-263`
  builds `Input` from it; `circuit.rs:144-148` constrains `C̃ = C + c_blind·G` against a tree
  member, and rerandomization is G-axis-only so the H-axis (amount) of C̃ equals the leaf C.
  Balance check (`rctSigs.cpp:1442`) runs unconditionally for FCMP++ via `is_rct_bulletproof_plus`.
  **No desync path found statically.**
- **Why still TOP active:** the refutation is a byte-identity + axis argument spanning a C++↔Rust
  FFI and the monero-oxide circuit. It is the highest-severity binding in the whole delta and the
  only thing standing between a malformed commitment and inflation. RESIDUAL-VERIFY items: (a)
  confirm `c_blind` enters on G only for **every** code path including batch (`prove.cpp`
  rerandomize); (b) confirm `incomplete_add_pub` has no completeness/soundness gap at equal-x
  (`gadgets/mod.rs` probe point) that would let `c_blind` absorb an H-component; (c) confirm no
  proof variant sets `pseudoOuts.size()` ≠ inputs so a slot is summed-but-unbound
  (`check_fcmp_pp_expanded_tx:73-74` says no — re-confirm at batch path).
- **Kill criterion:** prove that for every reachable verify path the exact bytes summed by
  `equalKeys` are the exact bytes constrained to a tree-member C with only a G-axis rerandomization
  offset — i.e. the H-axis (amount) component of every summed pseudoOut equals that of a real
  in-tree commitment. If shown, T2 is killed (inflation via commitment desync impossible).
- **Local-only validation:** Phase-A — re-read the five anchors above end-to-end, trace the
  `pseudo_outs` pointer from `rctSigs.cpp` through `fcmp_pp_types.cpp` into `lib.rs`/`circuit.rs`
  with no transformation other than `rct2pt`/`memcpy`/`read`. Phase-B (only if build feasible) —
  unit-harness `incomplete_add_pub` and the rerandomization on crafted points to confirm
  amount-axis isolation; **no network.**

### T-DS — Key-image torsion gate not invoked on the FCMP verify path
- **Rank: HIGH** (cryptonote_core dblsp=HIGH × the spent_keys lookup decision point).
- **Component:** monero-oxide ↔ cryptonote_core (C++ seam). 
- **Anchors:** `monero-oxide/ringct/fcmp++/src/lib.rs:234-267` (`verify`: L trusted, no torsion
  check); torsion gate that is NOT called: `monero-oxide/ed25519/src/point.rs:186-196`
  (`key_image()` rejects identity + non-torsion-free); the consensus dedup point
  `blockchain.cpp:3876` (`have_tx_keyimg_as_spent`). Interface watch-point #2.
- **Risk hypothesis:** the `L` passed into `FcmpPlusPlus::verify` is caller-trusted. If a
  small-order component can be added to `L` while SAL still verifies, the *same* output yields a
  *distinct* stored key image → the unified `spent_keys` table misses it → double-spend.
- **Adversarial verdict folded in (A6/A7/A23/A29/I1/I2 = STILL-HOLDS):** `invariant-regression.md`
  establishes the external subgroup gate `cryptonote_core.cpp:1117`
  (`scalarmultKey(ki, curveOrder())==identity`) runs **unconditionally for every `txin_to_key`**
  incl. FCMP++, before any proof. That is the load-bearing torsion/subgroup check and it survives.
  So the "missing Rust torsion check" is backstopped by the unconditional C++ subgroup check.
- **Why still active (not fully closed):** the refutation rests on `scalarmultKey(ki,l)==identity`
  being the *complete* defense (rejects any non-prime-order point) AND on it running on the exact
  byte-image used for the LMDB lookup. RESIDUAL-VERIFY: (a) confirm `check_tx_inputs_keyimages_domain`
  is reached on **every** FCMP accept path (block-add, pool, fluffy/batch, reorg re-add) — not just
  the single-tx path; (b) confirm the key image bytes checked at `:1117` are identical to those
  written by `add_spent_key` (no re-encode between). If both hold, T-DS is killed.
- **Kill criterion:** show the `l·KI==identity` subgroup check gates every consensus path that can
  insert into `spent_keys`, on the same bytes. 
- **Local-only validation:** Phase-A — grep all callers of `check_tx_inputs_keyimages_domain` /
  `have_tx_keyimg_as_spent` / `add_spent_key`; confirm ordering on each path. Phase-B — N/A
  (static is sufficient; subgroup check is statically present).

### T-ISOG — Unaudited isogeny / field constants in the leaf-encoding arithmetic
- **Rank: HIGH** (crypto theft=HIGH × leaf-encoding; a forged leaf is NOT catchable by balance).
- **Component:** `crypto` + `fcmp_pp`.
- **Anchors:** `crypto/crypto-ops-data.c:42-46` — six fe constants `fe_a_sub_d,fe_a0,fe_ap,
  fe_msqrt2b,fe_a_inv_3,fe_c` carry an **UNRESOLVED `TODO: double check these consts`**; consumed
  at `fcmp_pp/fcmp_pp_crypto.cpp:150,162,186,212,279` (point→Weierstrass / Ed↔Wei isogeny for the
  curve-tree leaf). `fcmp_pp_crypto.cpp:261-264` `torsion_check_vartime` self-labeled
  "WARNING: unvetted, needs academic review."
- **Risk hypothesis:** a wrong isogeny constant maps leaf inputs to the wrong curve points. If the
  map is still bijective over the wrong domain, a membership proof could verify for a leaf that
  does not correspond to any real on-chain commitment → spend of a non-existent output = direct
  inflation, silent at verify, NOT catchable by the balance check (which only sees the C++ side).
- **Adversarial verdict:** NOT separately refuted by the verdicts pass (the verdicts addressed
  consensus *control-flow* checks; this is a *primitive-correctness* item, scoped out of A34 which
  covers only legacy primitives — see `invariant-regression.md` A34 note). **Genuinely un-refuted.**
- **Kill criterion:** independently recompute the six constants from their definitions (Ed25519 ↔
  Wei25519 isogeny params) and confirm byte-equality with `crypto-ops-data.c`; confirm
  `point_to_ed_derivatives` / `fe_ed_derivatives_to_wei_x_y` implement the correct, injective map.
- **Local-only validation:** Phase-A — derive the constants symbolically from the curve parameters
  and compare. Phase-B (only with build) — a standalone arithmetic harness that round-trips known
  points through the isogeny and checks against a reference (sage/independent impl); **no network.**

### T-FAST — fast_check skip of FCMP++ proof verification (I3 input-proof-required)
- **Rank: HIGH** (cryptonote_core infl=HIGH × block-accept decision; maps to invariant I3).
- **Component:** `cryptonote_core`.
- **Anchors:** `blockchain.cpp:4639-4649` (`batch_verify_fcmp_pp_txs` under
  `#if PER_BLOCK_CHECKPOINT / if(!fast_check)`); per-tx `check_tx_inputs` under the same guard
  `:4824-4841`; `fast_check` set `:4534-4546`; checkpoint trust root `m_blocks_hash_of_hashes`
  `:5483-5496`, loaded `:6127-6155`.
- **Risk hypothesis:** under `fast_check`, FCMP++ input proofs (membership / SAL / linking-tag)
  are not cryptographically verified. If a block could reach the skip without matching the baked-in
  hash-of-hashes, an unverified (inflationary) FCMP tx could be accepted.
- **Adversarial verdict folded in (A30/A51/A47 = REFUTED):** the skip is the **pre-existing**
  PER_BLOCK_CHECKPOINT fast-sync path (legacy CLSAG verify was *already* skipped the same way at
  BASE `blockchain.cpp:4224`); FORK only adds the FCMP analog under the identical guard. `fast_check`
  fires ONLY when the block id byte-matches a compiled-in `expected_hash` derived from the baked
  `m_blocks_hash_of_hashes` (collision-resistant, developer-fixed, not attacker-controllable); any
  deviating block fails the memcmp and gets full verification. The double-spend key-image check is
  never under the skip. **Not reachable for a novel inflationary block.**
- **Why retained (low residual):** depends on the integrity of the compiled-in checkpoint blob and
  on non-checkpointed peers re-validating. RESIDUAL-VERIFY: confirm the hash-of-hashes covers only
  the pre-FCMP / historical segment and that the tip is always fully verified.
- **Kill criterion:** show `fast_check==true` is unreachable for any block carrying an
  unverified-novel FCMP tx (i.e. only baked-checkpoint historical blocks skip). 
- **Local-only validation:** Phase-A — trace `fast_check` assignment and the checkpoint blob range;
  confirm tip blocks never satisfy it. Static is sufficient.

### T-VERID — VerID cache short-circuit soundness + domain separation
- **Rank: MED-HIGH** (cryptonote_core infl=HIGH × cache-skip accept decision).
- **Component:** `cryptonote_core` + consensus_misc.
- **Anchors:** `make_input_verification_id` `tx_verification_utils.cpp:735-752` (FCMP:
  `H(HASH_KEY_TXHASH_AND_TREE_ROOT ‖ tx_hash ‖ tree_root)`), ring variant `:715`, dispatch `:754`;
  cache-skip `blockchain.cpp:3946-3961`; cache populate-after-verify `:902-913`; domain strings
  `cryptonote_config.h:298-299`.
- **Risk hypothesis:** if a "valid" verID could be returned for a tx whose balance/semantics or
  proof never actually ran, or if `HASH_KEY_TXHASH_AND_TREE_ROOT` aliases/prefixes
  `HASH_KEY_TXHASH_AND_MIXRING`, a spend proof could satisfy another tx's check → double-spend /
  skipped-verification inflation.
- **Adversarial verdict folded in (A9/A33 = REFUTED):** verID is recomputed FRESH every call
  (`:3949`) from the current DB tree root and compared byte-for-byte; on mismatch the token is
  nulled and full verification runs. The token is only ever set AFTER a successful verify
  (`:902-913`, `:3994`). Domains are null-terminated C-strings `"txhash_and_mixring"` vs
  `"txhash_and_tree_root"` — share prefix `"txhash_and_"` then diverge (`m`≠`t`); neither is a
  prefix of the other; the domain is selected by `is_rct_fcmp` which is itself committed in
  `tx_hash`. **No aliasing, no skip-without-verify.**
- **Why retained (low residual):** RESIDUAL-VERIFY the cache cannot be seeded across a reorg with a
  stale root (re-derivation hint path `blockchain.cpp:744-756`) such that a skip uses a root the
  proof was never verified against.
- **Kill criterion:** show every cache HIT requires a fresh recompute == stored, with the stored
  value only ever set post-verify against the resolved root. 
- **Local-only validation:** Phase-A static trace of all verID set/compare/null sites. Sufficient.

### T-COINBASE — Coinbase commitment → FCMP++ leaf (get_commitment routing)
- **Rank: MED-HIGH** (cryptonote_basic infl=med × miner-tx leaf seam; coinbase value is plaintext).
- **Component:** `cryptonote_basic` + `cryptonote_core` + `blockchain_db`.
- **Anchors:** `cryptonote_format_utils.cpp:1113-1131` (`get_commitment`: v2-noncoinbase=`outPk.mask`,
  v1/coinbase=`transparent_amount_commitments[amount]`); map build
  `tx_verification_utils.cpp:506-525` (`zeroCommitVartime(amount)`=`a·H+1·G`); leaf store
  `blockchain_db.cpp:233-247`; emission cap `blockchain.cpp:1467-1520`; recompute
  `db_lmdb.cpp:1738-1754`.
- **Risk hypothesis:** the original `component-diff.md` flagged that v2-coinbase might hit the
  `outPk.mask` branch (coinbase `outPk` unpopulated → garbage commitment into the leaf), and that
  `transparent_amount_commitments` is a new caller-controlled trust boundary that could feed an
  inflated commitment.
- **Adversarial verdict folded in (B1/A42/A46 = REFUTED):** coinbase is forced `RCTTypeNull`
  (`blockchain.cpp:1419-1421`); value is PLAINTEXT in `tx_out.amount`, summed type-independently and
  capped by `base_reward+fee`; the leaf commitment is the verifier-recomputed
  `zeroCommitVartime(amount)` keyed on the SAME plaintext amount (no attacker blinding freedom);
  `get_commitment` coinbase path returns the precomputed map value, NOT `outPk.mask`. The map is a
  node-internal deterministic memoization, not a network input. **No inflated/garbage commitment
  reaches the leaf.**
- **Why retained (low residual):** RESIDUAL-VERIFY that NO HF/version edge routes a coinbase output
  to the `outPk.mask` branch, and that the import path (`blockchain_import.cpp`) and `migrate_5_6`
  build the identical map (offline tree must not diverge from live tree).
- **Kill criterion:** show every coinbase/v1 output's leaf commitment is `zeroCommitVartime(amount)`
  on the consensus-capped plaintext amount on every build path (live, import, migrate). 
- **Local-only validation:** Phase-A — confirm the branch predicate in `get_commitment` never
  selects `outPk.mask` for coinbase; diff the three map-build sites for formula identity.

### T-OXIDE-SOUND — FCMP++ proof-system soundness (divisor dlog / GBP / shared-i_blind)
- **Rank: HIGH severity, but lower actionability** (new-surface inheriting A19/A28 HIGH; replaces
  CLSAG soundness). Effort = LARGE (deep ZK crypto). Ranked below the binding/primitive targets
  because the *bindings* (T2, T-DS, T-ISOG) are where a Monero-specific integration bug is far more
  likely than a break in the underlying ZK argument.
- **Component:** monero-oxide.
- **Anchors:** divisor dlog gadget `crypto/fcmps/ec-gadgets/src/dlog.rs:357-362,537-540` ("bits"
  NOT constrained to bits — soundness rests on the divisor argument); `Fcmp::verify`
  `crypto/fcmps/src/lib.rs:762-988` (trusts caller `layers`; root_blind PoK; two GBP statements);
  GBP backbone `crypto/generalized-bulletproofs/src/arithmetic_circuit_proof.rs`; shared-dlog
  key-image binding `circuit.rs:144` (`i_blind_u.dlog==i_blind_v.dlog`) cloned at verifier tape
  `lib.rs:818-854`; transcript `crypto/generalized-bulletproofs/src/transcript.rs:179`
  (commitment vector LENGTHS not transcripted).
- **Risk hypothesis (three strands):** (a) divisor-based dlog gadget unsound → membership forgery →
  spend of non-existent output = inflation; (b) the I-blind shared-dlog binding decouples (tape
  append-order / batched-challenge reuse) → key image forged independent of proven `I=Hp(O)` →
  double-spend; (c) `layers` trusted from proof framing + lengths not transcripted → proof over a
  forged sub-tree verifies → membership bypass.
- **Adversarial verdict folded in (A19/A28/A45/A47 = REFUTED at the integration level):** the
  verdicts establish that the C++ side pins `tree`=consensus root and `n_tree_layers`=DB value
  (`get_fcmp_tx_tree_root:106,114`), that `Input::new` rejects identity O/I/C, that the verifier
  tape clones `i_blind_v.dlog` from `i_blind_u.dlog`, and that aggregation is fail-closed. So the
  *integration* assumptions the Rust layer documents are enforced by C++. **What the verdicts do NOT
  do is prove the divisor argument / GBP themselves sound** — they assume the per-proof verifier
  returns false on a bad proof (explicitly carved out as "FCMP proof soundness, a separate target").
- **Why retained (genuinely un-refuted core):** strand (a) and the GBP backbone are the deepest,
  least-reducible soundness question; they were *assumed* by every REFUTED verdict. This is the one
  place a true protocol break (vs an integration slip) could live.
- **Kill criterion:** establish (or cite an MRL/academic proof of) soundness of the
  divisor-dlog + GBP arithmetic-circuit + IPA for the exact statement used, AND confirm the C++
  caller pins `layers`/`tree`/`key_images` so the trusted-input assumptions hold. Partial kills are
  acceptable per-strand.
- **Local-only validation:** Phase-A — read the gadgets + GBP against the FCMP++ paper / MRL
  write-ups; check the verifier-side tape construction line-by-line for the shared-dlog clone and
  the `layers`/length binding. Phase-B — N/A for soundness (cannot be "tested"; reason or cite).

### T-CURVETREE-DB — Curve-tree DB faithfulness, path resolution, reorg trim
- **Rank: MED** (blockchain_db dblsp=med × DB-build seam; defects here are mostly fail-closed).
- **Component:** `blockchain_db` + `cryptonote_core`.
- **Anchors:** path resolution `blockchain_db.cpp:487-611` / `db_lmdb.cpp:1765-1824`
  (`get_path_by_unified_id`, `find_leaf_idx_by_unified_id_bounded_search`); `MDB_NEXT_MULTIPLE`
  first-entry skip `db_lmdb.cpp:2412`; tree grow/trim `blockchain_db.cpp:313-455`,
  `db_lmdb.cpp:1826-1888`; reorg `remove_block→trim_block` `db_lmdb.cpp:876-892`; off-by-one
  `add_block` return `:307`; root read for verify `db_lmdb.cpp:2072-2083`.
- **Risk hypothesis:** a wrong/missing leaf, a faulty reorg trim, or an off-by-one height
  attribution could let an output be provable that should not be, or unlock early → spend
  authorization gap.
- **Adversarial verdict folded in (A46/A52/A33 = REFUTED):** the consensus verifier reads the tree
  ROOT directly from `tree_edges` (`get_tree_root_at_blk_idx`), NOT via path resolution; the path
  functions have ZERO consensus callers (only RPC `get_path_by_unified_id.bin` + `wallet2.cpp`) —
  a defect there breaks *wallet spendability* (fail-closed), not consensus acceptance. A tree-build
  defect yields a deterministically-wrong root that fails the block-header root binding
  (`blockchain.cpp:4593-4604`) → block rejected (fail-closed), not money. Reorg trims the tree on
  every pop via `trim_block`, rebuilt from snapshotted edges. **Confined to availability, not
  inflation.**
- **Why retained (low residual):** RESIDUAL-VERIFY the leaf COMMITMENT inserted equals the
  range-proved/balance-checked commitment on every path (overlaps T2/T-COINBASE), and that
  off-by-one cannot make an immature output enter a referenceable root early.
- **Kill criterion:** show consensus verification never depends on path resolution, and the
  block-header root binding rejects any divergent tree. 
- **Local-only validation:** Phase-A — grep consensus callers of the path functions (expect none);
  confirm the root-binding reject path. Sufficient.

### T-HASHTOPOINT — biased/unbiased Hp(O) dispatch (key-image generator selection)
- **Rank: MED-HIGH** (crypto dblsp=med × key-image seam; double-spend class).
- **Component:** `crypto` + `fcmp_pp` + `carrot_impl`.
- **Anchors:** `crypto.cpp:621-652` (`unbiased_hash_to_ec`), `:660-665`
  (`derive_key_image_generator` dispatch); selector `output_opening_types.cpp:353-368`
  (`use_biased_hash_to_point`); node-side fix `curve_trees.cpp:136-146`,
  `fcmp_pp_types.cpp:365-376`; carrot device `carrot_core/device.h:204` (`use_biased` flag).
- **Risk hypothesis:** if the biased/unbiased selection could diverge between the key image the
  prover computes and the `I` committed in the leaf, the same output yields two key images →
  double-spend.
- **Adversarial verdict folded in (Target #1 = CLOSED, `cross-scheme-spent-set.md`):** the selector
  is keyed on the output's IMMUTABLE on-chain target type (`txout_to_carrot_v1`→unbiased,
  legacy→biased); the NODE fixes `I=Hp(O)` per that type when building the tree; the membership
  proof binds the spent `I~` to that committed `I`; the verifier never recomputes `Hp(O)`. Prover
  has no freedom. **Designed-out.**
- **Why retained (low residual):** RESIDUAL-VERIFY the node-side `use_biased_hash_to_point(OutputPair)`
  and the leaf-build dispatch agree for every target variant, and that no future output type lands
  in the wrong branch. 
- **Kill criterion:** show the leaf-build hash variant is a pure function of the on-chain target
  type and matches the legacy `generate_key_image` hash for legacy outputs (it does — biased).
- **Local-only validation:** Phase-A static — already largely done in `cross-scheme-spent-set.md`;
  re-confirm the two dispatch sites byte-for-byte.

---

## CLOSED / RESOLVED (recorded; do not re-open without new evidence)

| id | item | status | reason |
|---|---|---|---|
| **T1** | Cross-scheme spent-set replay (plan target #1) | **CLOSED / designed-out** | `cross-scheme-spent-set.md`: FCMP++ linking tag IS the legacy key image; one unified `spent_keys` table; checked before the RCT-type branch; key image invariant across schemes via the full binding chain (immutable target type → node-fixed `I=Hp(O)` → committed in leaf → bound by membership; verifier never recomputes `Hp(O)`). |
| I3 | Spend-authorization + output existence/maturity + no-double-spend | **REFUTED** | Equivalent-or-stronger replacement chain (SAL+membership for auth; tree-root-from-DB + structural maturity for existence; unchanged KI dedup for double-spend). No enforcing check absent on a reachable path. Substance retained as T-DS/T-OXIDE-SOUND residuals. |
| I4 | Output amount-commitment well-formedness across leaf insertion | **REFUTED** | Single source of truth `outPk.mask` (BP+ range-proved, balance-checked); leaf reuses it verbatim (torsion-clear only); coinbase deterministic from plaintext amount; carrot `k_a` is wallet-side only. Residual amount-side checks live in T2. |
| I6 | Balance equality + commitment-to-zero binding of pseudoOut | **REFUTED** | Legacy C++ balance still runs for FCMP++; single non-divergent value source (C̃ from pseudoOuts); C̃ bound to in-tree C by membership + to tx by SAL. = active **T2** residual. |
| I7 | RCT/output type whitelist gating | **REFUTED** | Whitelist extended (not loosened), fail-closed at every HF boundary; new carrot↔FCMP / tagged↔BP+ binding closes the new cell; FCMP range+balance identical-or-stronger. |
| B1 | Coinbase reward-cap arithmetic | **REFUTED** | Type-independent plaintext sum intact; faithful leaf via verifier-recomputed `zeroCommitVartime(amount)`. = active **T-COINBASE** residual. |
| B3 | Fee non-negative / no overflow / fee-in-balance == fee-credited | **REFUTED** | `fee·H` in balance unchanged; fee funded by real inputs via the same pseudoOuts (= T2); fee-credit/overflow math unchanged. |
| A9 | Verification-ID cache skip soundness | **REFUTED** | verID = domain-separated `H(tx_hash‖tree_root)`, fresh-recompute-and-compare, populate-after-verify, distinct non-prefix domains. = active **T-VERID** residual. |
| A15 | BP+ output-count / M-padding tight binding | **REFUTED** | Entire A15 chain preserved byte-for-byte; FCMP++ rides BP+; new caps only narrow the accept set. |
| A16 | Every reachable rv.type runs range AND balance | **REFUTED** | FCMP++ runs BP+ range + unconditional `equalKeys` balance via `is_rct_bulletproof_plus`; type gating fail-closed. |
| A19 | CLSAG verifier soundness (3 jobs) | **REFUTED at integration** | Replaced by SAL (KI binding) + membership (signer-owns-member, C̃↔C) + unchanged C++ balance; cross-bound by shared I~/C~. Underlying ZK soundness = **T-OXIDE-SOUND**. |
| A21 | Exactly-one-pseudoOut-per-input count binding | **REFUTED** | Triple-bound: `pseudoOuts==vin==key_images` (`check_fcmp_pp_expanded_tx`), proof-len locked to input count, each pseudoOut 1:1 to a SAL+membership proof. |
| A28 | Ring-member validity (existence/maturity/no-type-confusion/atomic) | **REFUTED** | Replaced by DB-sourced tree root + membership proof; maturity structural (last_locked_block); no wire-controlled root; KI dedup unchanged. |
| A30 | Mempool-vs-block validation divergence | **REFUTED** | fast_check is the pre-existing checkpoint fast-path (= T-FAST); verID skip backed by prior batch-verify; KI check never bypassed. |
| A32 | HF16→HF17 transition soundness | **REFUTED** | `+1` voted-fork lookahead; pool re-validated at boundary; inflation invariants HF-independent; `migrate_5_6` mints nothing (fail-closed on wrong root). |
| A33 | Reorg/rollback consistency | **REFUTED** | Curve tree trimmed on every pop (`trim_block`), faithfully rebuilt from snapshot edges; verID fresh-recompute; double-spend table rolled back independently. = T-CURVETREE-DB residual. |
| A42 | Coinbase structural edges (no hidden value, RCTTypeNull) | **REFUTED** | RCTTypeNull mandatory for coinbase; carrot coinbase value plaintext; leaf commitment verifier-recomputed; grace period does not weaken coinbase. |
| A45 | Composition-completeness (MRL-0005 7-clause) | **REFUTED** | All 7 clauses map to present enforced checks; C2 (input-amount) = T2 binding; C5 = Target #1 CLOSED; remaining work is the formal write-up. |
| A46 | DB-faithfulness (atomicity / dup-reject / round-trip) | **REFUTED** | `transparent_amount_commitments` deterministic from plaintext amount (no blinding freedom); storage==verification path; new tables atomic in the block write txn. = T-CURVETREE-DB residual. |
| A47 | Worker-failure aggregation fail-closed | **REFUTED** | All three new FCMP parallel sites init-false + AND-reduce + reject/throw-to-reject; fast_check is checkpoint-gated; conditional only on per-proof verifier = T-OXIDE-SOUND. |
| A51 | Fast-path checkpoint-gated suppression | **REFUTED** | Same as A30/T-FAST: skip moved under the identical unchanged checkpoint-trust guard; trust root baked-in, not attacker-controllable. |
| A52 | Ring-member integrity / path resolution fail-closed | **REFUTED** | Path-resolution funcs have ZERO consensus callers (wallet/RPC only); consensus reads root from `tree_edges`; defect = denial-of-spend, not inflation. = T-CURVETREE-DB residual. |
| A53 | Error-code taxonomy fail-closed | **REFUTED** | All three new FCMP error paths net to reject on the consensus path; the two "soft" sites are relay/optimization only with conservative failure modes. |
| A54 | HF output-type whitelist / transition | **REFUTED** | Strictly stronger than BASE: same-type rule hoisted unconditional + new output↔proof-type binding; fail-closed default. |
| A57 | HF schedule well-formedness | **REFUTED (deployment caveat)** | `add_fork` monotonicity guard intact for 18 rows; the mock mainnet HF17/18 heights are a PREMATURE-ACTIVATION / fail-closed *deployment* risk (node can't sync past mock height), NOT a consensus inflation rule break. Tracked in `open-questions.md`. |

**DOWNGRADED-WALLET-ONLY / REFUTED (out of the inflation hunt):** wallet `sanity_check()` skip on the
Carrot path (`wallet2.cpp:10697`), removed wallet overflow guards (`wallet2.cpp:2543`), tx-builder
self-checks, scanning/commitment-recompute, RPC tree-seeding (`set_init_tree_sync_data`), Carrot
address derivation / view-tags / Janus, P2P/display/cold-signing plumbing. All node-backstopped or
non-consensus; OUT-OF-CHARTER per the Carrot scope bound.

---

## Suggested execution order (effort-aware)

1. **T2** (top active; mostly static byte-identity trace — medium effort, highest value).
2. **T-ISOG** (genuinely un-refuted primitive; medium-high effort; needs independent constant recompute).
3. **T-DS** + **T-VERID** + **T-FAST** + **T-COINBASE** (low residual, mostly static confirmation —
   batchable into one consolidation pass).
4. **T-OXIDE-SOUND** (largest effort; the irreducible ZK-soundness core every verdict assumed).
5. **T-CURVETREE-DB** + **T-HASHTOPOINT** (low residual; static confirmation; overlap T2/Target #1).
